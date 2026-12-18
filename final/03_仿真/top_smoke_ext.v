`timescale 1ns / 1ps
//=====================================================================
// top_smoke_ext —— 外部 8 路输入冒烟版（不改 src\ 任何文件）
//---------------------------------------------------------------------
// 目的：把 J5 外部 8 路（Arduino）接进来，走完整的
//       触发 → 640 点缓存 → VGA 显示，验证 "Arduino → EGO1" 通路。
//
// 复用（全部原样，不做任何修改）：
//   src\shift_gen.v / trigger_compare.v / capture_ctrl.v / trigger_word.v
//   src\vga_timing.v / wave_render.v / cursor_ctrl.v / key_debounce.v / key_repeat.v
//   src_extra\input_sync.v
//   sim\wave_ram.v
//
// 与主线 top.v / top_smoke_acq 的区别只有两处：
//   1) 多一个 ext_in[7:0]（J5 连续奇数脚 15/17/19/21/23/25/27/29），先经 input_sync 两级同步；
//   2) 数据源二选一：din = use_ext ? ext_sync : sig_out
//      use_ext 由按键 S1 翻转（上电默认内置，按 S1 切外部；S6 复位回默认）。
//   3) 显示窗口走 src\disp_window.v：帧首锁存 + 未冻结时慢滚（内置源终于"看得见在动"）。
//
// 触发字：拨码 sw[7:0] → trigger_word
//   内置源 walking-1：非 one-hot 回落 0x80（否则永不触发、画面不冻结）
//   外部计数器：直接用原始拨码值（0x00~0xFF 任意值都会出现）
//
// 【显示比例 STEP】外部源（Arduino 8 位计数器，每 20µs 走一步）用 STEP=1：
//   一屏 640 个样点 = 100kHz 采样 6.4ms ≈ 1.25 个计数器周期，
//   于是 8 路跳变间距正好是 2/4/8/16/32/64/128/256 px —— 频率阶梯一眼可见。
//   内置走马灯演示请改用 smoke\top_smoke_roll.v（STEP=40，一屏 2 个周期）。
//   ⚠ 注意 Arduino 的步进是 ~45-50kHz，正好在 100kHz 采样的奈奎斯特边缘，
//     所以 CH0（最快那路）看着会有点毛刺/抖动，属正常混叠；CH1 以上都很干净。
//     想让 CH0 也干净：把 ino 里的 STEP_US 从 20 改到 40（步进 25kHz）。
//
// 约束：复用 src\EGO1.xdc（基础端口）+ smoke\top_smoke_ext_extra.xdc（新增端口）。
//=====================================================================
module top_smoke_ext #(
    parameter DIV                 = 1000,      // 100MHz/1000 = 100kHz 采样节拍
    parameter KEY_PRESS_LEVEL     = 1'b1,      // EGO1 通用键：按下=1
    parameter KEY_DEBOUNCE_CNT    = 999_999,   // 10ms @100MHz
    parameter STEP_INT            = 40,        // 内置源的显示密度（一屏 640/40 = 16 个样点）
                                               // 外部源固定 STEP=1（一屏 640 个样点 = 6.4ms）
    parameter KEY_REPEAT_DELAY    = 40_000_000,// 按住 400ms 开始连发
    parameter KEY_REPEAT_INTERVAL = 400_000,   // 连发间隔 4ms
    parameter USE_EXT_DEFAULT     = 1'b0,      // 上电默认：0=内置（一定好看），按 S1 切外部
    // 内置源的触发字口径（外部源不受影响：外部直接用原始拨码值）
    parameter TW_STRICT           = 1'b1,      // 1=严格：非 one-hot 不回落（能证明"真采集"）
    parameter TW_ZERO_TO_80       = 1'b1,      // 严格模式下：拨码全 0 仍按 0x80 触发（上电就能出图）
    parameter TW_RESTART_CNT      = 999_999,   // 拨码稳定多少拍算"换触发字"（10ms，仿真可压小）
    parameter ROLL_FRAMES         = 4          // 未冻结时每几帧滚 1 个样点（1=快，4=1.07s 一屏，8=慢）
)(
    input  wire       clk,         // 100MHz
    input  wire       rst_n,       // S6/P15，低有效
    input  wire [7:0] sw,          // 8 拨码 = 触发字 TW
    input  wire       key_mode,    // S2：切触发位置
    input  wire       key_left,    // S3：游标左
    input  wire       key_right,   // S0：游标右
    input  wire       key_src,     // S1：自测/外部 切换
    input  wire [7:0] ext_in,      // J5 外部 8 路
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [7:0] led,         // 游标处 8 路电平
    output wire       led_capturing,
    output wire       led_captured,
    output wire       led_hold
);

    //=================================================================
    // 0) 外部输入两级同步（异步输入 → 100MHz 域）
    //=================================================================
    wire [7:0] ext_sync;
    input_sync #(.W(8)) u_ext_sync (
        .clk(clk), .rst_n(rst_n),
        .async_in(ext_in), .sync_out(ext_sync)
    );

    //=================================================================
    // 0b) VGA 坐标/使能先声明（vga_timing 在 §9 才例化，disp_window 要用帧首）
    //=================================================================
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    wire        frame_start = pix_en && (pix_x == 10'd0) && (pix_y == 10'd0);

    //=================================================================
    // 1) 按键消抖（S2/S3/S0 + 源切换 S1）
    //=================================================================
    wire mode_pulse, left_pulse, right_pulse, src_pulse;
    wire left_level, right_level;

    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_mode
        (.clk(clk), .rst_n(rst_n), .key_in(key_mode), .key_out(mode_pulse), .key_level());
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_left
        (.clk(clk), .rst_n(rst_n), .key_in(key_left), .key_out(left_pulse), .key_level(left_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_right
        (.clk(clk), .rst_n(rst_n), .key_in(key_right), .key_out(right_pulse), .key_level(right_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_src
        (.clk(clk), .rst_n(rst_n), .key_in(key_src), .key_out(src_pulse), .key_level());

    // 长按连发（游标快速移动）
    wire left_rep, right_rep;
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_left
        (.clk(clk), .rst_n(rst_n), .level(left_level), .pulse(left_rep));
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_right
        (.clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep));

    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    //=================================================================
    // 2) 源选择：S1 翻转，上电默认外部
    //=================================================================
    reg use_ext;
    // 上电默认值：FPGA 配置后寄存器默认是 0（=内置），这里用 initial 把它设成
    // USE_EXT_DEFAULT（默认 1=外部），这样烧完不用按 S6 复位就直接是外部模式。
    initial use_ext = USE_EXT_DEFAULT;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)        use_ext <= USE_EXT_DEFAULT;
        else if (src_pulse) use_ext <= ~use_ext;
    end

    //=================================================================
    // 3) 触发字（拨码两级同步 + 有效性）
    //   内置 walking-1 只有 one-hot 才命中。这里用"严格 + 全 0 保底"这一档：
    //     sw = 0x00       → 视作 0x80（上电拨码全关也能正常出图、画面定格）
    //     sw = one-hot    → 原样（正常触发）
    //     sw = 其它非法值 → 原样，永不命中 → 画面一直滚动/重新捕获
    //                       （这正是"真采集"和"假 RAM"最直观的区别）
    //   外部计数器 0x00~0xFF 都会出现 → 直接用原始同步拨码值，任意 8 位都能触发。
    //=================================================================
    wire [7:0] tw_internal;   // 内置用：严格 + 全 0 保底
    wire [7:0] sw_sync;       // 原始同步拨码（未回落）
    wire       restart;
    trigger_word #(
        .REVERSE    (1'b0),
        .STRICT     (TW_STRICT),
        .ZERO_TO_80 (TW_ZERO_TO_80),
        .RESTART_CNT(TW_RESTART_CNT)
    ) u_tw (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .tw(tw_internal), .sw_sync(sw_sync), .one_hot(), .restart(restart)
    );

    // 内置源走回落（非 one-hot → 0x80）；外部源用原始值（任意 8 位都有效）
    wire [7:0] trigger_word = use_ext ? sw_sync : tw_internal;

    //=================================================================
    // 4) 数据源：内置走马灯 or 外部 8 路
    //=================================================================
    wire       shift_en;
    wire [7:0] sig_out;
    shift_gen #(.DIV(DIV)) u_shift (
        .clk(clk), .rst_n(rst_n),
        .shift_en(shift_en), .sig_out(sig_out)
    );

    wire [7:0] din = use_ext ? ext_sync : sig_out;

    // 源切换 / 触发字变化 → 重新采集（避免新旧数据混一屏）
    wire restart_all = restart | src_pulse;

    //=================================================================
    // 5) 触发比较 + 捕获状态机
    //=================================================================
    wire trig_pulse, wr_en, capturing, captured;
    trigger_compare u_trig (
        .clk(clk), .rst_n(rst_n),
        .signal_in(din), .trigger_word(trigger_word),
        .trig_pulse(trig_pulse)
    );
    capture_ctrl #(.DEPTH(640)) u_ctrl (
        .clk(clk), .rst_n(rst_n),
        .sample_en(shift_en), .trig_pulse(trig_pulse), .restart(restart_all),
        .wr_en(wr_en), .capturing(capturing), .captured(captured)
    );

    //=================================================================
    // 6) 窗口计算（与 top_shift_ram 完全一致，只是数据源是 din）
    //=================================================================
    // 触发模式：0=左 1=中 2=右
    reg [1:0] trig_mode;
    always @(posedge clk) begin
        if (!rst_n)          trig_mode <= 2'd0;
        else if (mode_pulse) trig_mode <= (trig_mode == 2'd2) ? 2'd0 : trig_mode + 1'b1;
    end

    // 触发列（像素）：0 / 320 / 639 —— 左 / 中 / 右 三种触发位置
    wire [9:0] trig_px = (trig_mode == 2'd0) ? 10'd0 :
                         (trig_mode == 2'd1) ? 10'd320 : 10'd639;

    // offset 单位=样点，随"时间基准"变：
    //   外部（STEP=1）  ：0/320/639 个样点
    //   内置（STEP=40） ：0/40 /320/40 /639/40 = 0/8/15 个样点
    wire [9:0] offset = use_ext ? trig_px : (trig_px / STEP_INT);

    wire [9:0] wr_addr;
    wire [10:0] start_sum = {1'b0, wr_addr} + (11'd640 - {1'b0, offset});
    wire [9:0]  start_addr = (start_sum >= 11'd640) ? (start_sum - 11'd640) : start_sum[9:0];

    //=================================================================
    // 6b) 显示窗口起点：交给 disp_window 统一管
    //     · 未冻结（strict 模式下拨了非 one-hot 触发字）→ 帧首锁存 + 每 ROLL_FRAMES
    //       帧滚 1 个样点 → 画面干净地匀速左移（不再是"定格的花屏"）
    //     · 已冻结 → 直接用捕获窗口 start_addr，整帧稳定
    //=================================================================
    wire [9:0] disp_base;
    disp_window #(.DEPTH(640), .ROLL_FRAMES(ROLL_FRAMES)) u_win (
        .clk(clk), .rst_n(rst_n),
        .frame_start(frame_start),
        .hold(captured),
        .start_addr(start_addr),
        .base(disp_base)
    );

    //=================================================================
    // 7) 游标：左右一键一格；像素列 → 样点序号（寄存 1 拍拆长路径）
    //=================================================================
    wire [9:0] cursor_x;
    cursor_ctrl u_cursor (
        .clk(clk), .rst_n(rst_n),
        .left(left_step), .right(right_step),
        .cursor_x(cursor_x)
    );

    reg [9:0] cursor_samp;
    always @(posedge clk) begin
        if (!rst_n) cursor_samp <= 10'd0;
        // 外部源一屏 640 点（STEP=1）→ 样点序号就是列号；
        // 内置源一屏 16 点（STEP=40）→ 要除以 40
        else        cursor_samp <= use_ext ? cursor_x : (cursor_x / STEP_INT);
    end

    // 游标读地址必须跟着"屏幕上实际显示的窗口"走，否则 LED 和画面差一个窗口
    wire [10:0] cursor_sum = {1'b0, disp_base} + {1'b0, cursor_samp};
    wire [9:0]  cursor_rd_addr = (cursor_sum >= 11'd640) ? (cursor_sum - 11'd640) : cursor_sum[9:0];

    //=================================================================
    // 8) 640×8 环形缓存（1 写 2 读）
    //=================================================================
    wire [9:0] rd_addr_int, rd_addr_ext;
    wire [7:0] rd_data_render, cur_data;

    // 两个渲染器各有自己的读地址，按当前信号源二选一送给 RAM
    wire [9:0] rd_addr_render = use_ext ? rd_addr_ext : rd_addr_int;

    wave_ram #(.DEPTH(640)) u_ram (
        .clk(clk), .rst_n(rst_n),
        .wr_en(wr_en), .wr_data(din), .wr_addr(wr_addr),
        .rd_addr(rd_addr_render),  .rd_data(rd_data_render),
        .rd_addr2(cursor_rd_addr), .rd_data2(cur_data)
    );

    //=================================================================
    // 9) VGA 时序 + 渲染（pix_en/pix_x/pix_y 已在 §0b 声明）
    //    ★ 两套时间基准，跟着信号源自动切：
    //      内置走马灯：STEP=40 → 一屏 16 个样点（2 个周期），和 top_smoke_roll 一样好看
    //      外部 8 路  ：STEP=1  → 一屏 640 个样点（6.4ms），能看到 Arduino 计数器的阶梯
    //    两套都用同一份 RAM 数据，只是"每样点占几列"不同。
    //=================================================================
    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    // 橙线只在"已捕获"时才有意义（滚动状态下没有触发点）→ 滚动时用 999 关掉
    wire [9:0] trig_px_show = captured ? trig_px : 10'd999;

    wire [11:0] rgb_int, rgb_ext;
    wire [11:0] rgb = use_ext ? rgb_ext : rgb_int;

    // 内置源：主线的渲染器（STEP=40，一屏 16 点）
    wave_render #(.STEP(STEP_INT), .NSAMP(640/STEP_INT)) u_wave_int (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(disp_base), .trig_px(trig_px_show),
        .cursor_x(cursor_x), .hold(captured),
        .rd_data(rd_data_render), .rd_addr(rd_addr_int),
        .rgb(rgb_int)
    );

    // 外部源：smoke 的实验副本（STEP=1，一屏 640 点）——主线 src\wave_render.v 不动
    wave_render_x #(.STEP(1), .NSAMP(640)) u_wave_ext (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(disp_base), .trig_px(trig_px_show),
        .cursor_x(cursor_x), .hold(captured),
        .rd_data(rd_data_render), .rd_addr(rd_addr_ext),
        .rgb(rgb_ext)
    );

    //=================================================================
    // 10) 输出
    //=================================================================
    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

    assign led           = cur_data;   // 8 LED = 游标处 8 路电平
    assign led_capturing = capturing;
    assign led_captured  = captured;
    assign led_hold      = captured;

endmodule
