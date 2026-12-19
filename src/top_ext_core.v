`timescale 1ns / 1ps
//=====================================================================
// top_ext_core —— 带外部源的完整功能核心（strict / unstrict 共用）
//---------------------------------------------------------------------
// 本文件只做"例化 + 连线"，功能都在下面的模块里：
//   src_select      : 内置/外部源选择 + 拨码触发字（strict 参数可被 strict_dip 运行时覆盖）
//   clk_gear        : S4 按键切 100/50/20 kHz
//   shift_gen_sel   : 3 个 shift_gen + 档位 mux
//   auto_rearm      : DIP0 连续模式，捕获后自动重新等触发
//   freq_measure    : 外部 CH0 频率测量（100ms 闸门，10Hz 分辨率）
//   text_overlay_freq: VGA 底部 "TW=xx Fs=xxxkHz T=±NNNNNus Fin=xxxxxHz"
//   其余            : 复用 src\ 里的模块；预触发分支把本文件的存储/渲染例化
//                     参数化为 1280 深/11 位地址，基础模块默认仍是 640/10。
//
// top_strict.v / top_unstrict.v 用 TRIG_STRICT 固定模式；top_merged.v 用 T5 拨码
// （strict_dip）在运行时切换。三者共用本核心。
//=====================================================================
module top_ext_core #(
    parameter TRIG_STRICT        = 1'b0,       // 0=非 one-hot 回落 0x80；1=严格
    parameter ZERO_TO_80         = 1'b1,       // STRICT=1 时全 0 是否回落 0x80
    parameter USE_EXT_DEFAULT    = 1'b0,       // 上电默认：0=内置，1=外部
    parameter STEP_INT           = 40,         // 内置源一屏 16 点 = 2 周期
    parameter ROLL_FRAMES        = 4,          // 未冻结时每几帧滚 1 点
    parameter AUTO_HOLD_CNT      = 10_000_000, // 连续模式：捕获后保持 100ms
    parameter KEY_DEBOUNCE_CNT   = 999_999,    // 10ms
    parameter KEY_PRESS_LEVEL    = 1'b1,       // EGO1 通用键按下=1
    parameter KEY_REPEAT_DELAY   = 40_000_000, // 400ms
    parameter KEY_REPEAT_INTERVAL= 400_000,    // 4ms
    parameter TW_RESTART_CNT     = 999_999,    // 拨码稳定 10ms 算换字
    parameter DIV_100K           = 1000,       // 100MHz / 1000 = 100kHz
    parameter DIV_50K            = 2000,
    parameter DIV_20K            = 5000
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,          // 拨码 = 触发字
    input  wire       strict_dip,  // 运行时模式：0=宽松，1=严格（T5）
    input  wire       key_mode,    // S2：触发位置
    input  wire       key_left,    // S3：游标左
    input  wire       key_right,   // S0：游标右
    input  wire       key_src,     // S1：内置/外部切换
    input  wire       key_clk,     // S4：100/50/20kHz 档位
    input  wire       dip_cont,    // DIP0：0=单次，1=连续
    input  wire [7:0] ext_in,      // J5 外部 8 路
    input  wire [2:0] freq_sel,    // 测频通道选择：V4/R3/T3 = bit2/1/0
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

    // 预触发版：存储器放 1280 点 = 触发前历史 640 + 触发后 640。
    // 显示窗口仍是 640 点；capture_ctrl 仍然只负责“触发后再写 640 点”。
    localparam MEM_DEPTH = 1280;
    localparam MEM_AW    = 11;
    localparam WIN_DEPTH = 640;

    //=================================================================
    // 0) VGA 时序 / 帧首
    //=================================================================
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    wire        frame_start = pix_en && (pix_x == 10'd0) && (pix_y == 10'd0);

    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    //=================================================================
    // 1) 按键：S2 模式 / S3 左 / S0 右 / S4 时钟档位
    //    S1 在 src_select 内部消抖
    //=================================================================
    wire mode_pulse, left_pulse, right_pulse, clk_pulse;
    wire left_level, right_level;

    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_mode
        (.clk(clk), .rst_n(rst_n), .key_in(key_mode), .key_out(mode_pulse), .key_level());
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_left
        (.clk(clk), .rst_n(rst_n), .key_in(key_left), .key_out(left_pulse), .key_level(left_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_right
        (.clk(clk), .rst_n(rst_n), .key_in(key_right), .key_out(right_pulse), .key_level(right_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_clk
        (.clk(clk), .rst_n(rst_n), .key_in(key_clk), .key_out(clk_pulse), .key_level());

    wire left_rep, right_rep;
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_left
        (.clk(clk), .rst_n(rst_n), .level(left_level), .pulse(left_rep));
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_right
        (.clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep));

    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    //=================================================================
    // 2) 采样时钟档位：S4 按键 -> sel / fs_khz -> 三选一 shift_gen
    //=================================================================
    wire [1:0]  clk_sel;
    wire [15:0] fs_khz;

    clk_gear #(.DEFAULT_SEL(2'd0)) u_gear (
        .clk(clk), .rst_n(rst_n), .pulse(clk_pulse),
        .sel(clk_sel), .fs_khz(fs_khz)
    );

    wire       shift_en;
    wire [7:0] sig_out;
    shift_gen_sel #(
        .DIV_100K(DIV_100K), .DIV_50K(DIV_50K), .DIV_20K(DIV_20K)
    ) u_shift_sel (
        .clk(clk), .rst_n(rst_n), .sel(clk_sel),
        .shift_en(shift_en), .sig_out(sig_out)
    );

    //=================================================================
    // 3) 源选择 + 触发字
    //=================================================================
    wire [7:0] din, trigger_word;
    wire       use_ext, src_pulse, tw_restart;

    src_select #(
        .STRICT(TRIG_STRICT), .ZERO_TO_80(ZERO_TO_80),
        .RESTART_CNT(TW_RESTART_CNT),
        .KEY_DEBOUNCE_CNT(KEY_DEBOUNCE_CNT),
        .KEY_PRESS_LEVEL(KEY_PRESS_LEVEL),
        .USE_EXT_DEFAULT(USE_EXT_DEFAULT)
    ) u_src (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(strict_dip), .key_src(key_src),
        .ext_in(ext_in), .sig_out(sig_out),
        .din(din), .trigger_word(trigger_word),
        .use_ext(use_ext), .src_pulse(src_pulse), .tw_restart(tw_restart)
    );

    //=================================================================
    // 4) 触发比较 + 捕获状态机 + 连续模式自动重触发
    //=================================================================
    wire trig_pulse, wr_en, capturing, captured;
    wire auto_restart;
    wire restart_all = tw_restart | src_pulse | clk_pulse | auto_restart;

    trigger_compare u_trig (
        .clk(clk), .rst_n(rst_n),
        .signal_in(din), .trigger_word(trigger_word),
        .trig_pulse(trig_pulse)
    );

    capture_ctrl #(.DEPTH(WIN_DEPTH), .HIST_MIN(WIN_DEPTH)) u_ctrl (
        .clk(clk), .rst_n(rst_n),
        .sample_en(shift_en), .trig_pulse(trig_pulse), .restart(restart_all),
        .wr_en(wr_en), .capturing(capturing), .captured(captured)
    );

    auto_rearm #(.HOLD_CNT(AUTO_HOLD_CNT)) u_auto (
        .clk(clk), .rst_n(rst_n),
        .en_async(dip_cont), .captured(captured),
        .frame_start(frame_start), .restart(auto_restart)
    );

    //=================================================================
    // 5) 窗口 / 触发位置
    //=================================================================
    reg [1:0] trig_mode;
    always @(posedge clk) begin
        if (!rst_n)          trig_mode <= 2'd0;
        else if (mode_pulse) trig_mode <= (trig_mode == 2'd2) ? 2'd0 : trig_mode + 1'b1;
    end

    wire [9:0] trig_px = (trig_mode == 2'd0) ? 10'd0 :
                         (trig_mode == 2'd1) ? 10'd320 : 10'd639;

    // 外部（STEP=1）用 0/320/639 个样点；内置（STEP=40）用 0/8/15 个样点
    wire [9:0] offset = use_ext ? trig_px : (trig_px / STEP_INT);

    wire [MEM_AW-1:0] wr_addr;
    // 触发后写 640 点后，wr_addr = T + 640 (mod 1280)；
    // 窗口起点要的是 T - offset，所以 wr_addr + 640 - offset 再按 1280 回卷。
    wire [11:0] start_sum  = {1'b0, wr_addr} + (12'd640 - {2'b0, offset});
    wire [MEM_AW-1:0] start_addr = (start_sum >= 12'd1280)
                                 ? (start_sum - 12'd1280)
                                 : start_sum[MEM_AW-1:0];

    wire [MEM_AW-1:0] disp_base;
    disp_window #(
        .DEPTH(MEM_DEPTH), .ROLL_FRAMES(ROLL_FRAMES), .AW(MEM_AW)
    ) u_win (
        .clk(clk), .rst_n(rst_n),
        .frame_start(frame_start),
        .hold(captured),
        .start_addr(start_addr),
        .base(disp_base)
    );

    //=================================================================
    // 6) 游标 / 样点号 / 读地址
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
        else        cursor_samp <= use_ext ? cursor_x : (cursor_x / STEP_INT);
    end

    wire [11:0] cursor_sum = {1'b0, disp_base} + {2'b0, cursor_samp};
    wire [MEM_AW-1:0] cursor_rd_addr = (cursor_sum >= 12'd1280)
                                       ? (cursor_sum - 12'd1280)
                                       : cursor_sum[MEM_AW-1:0];

    //=================================================================
    // 7) 1280x8 环形缓存（640 触发前 + 640 触发后）+ 两个渲染器
    //=================================================================
    wire [MEM_AW-1:0] rd_addr_int, rd_addr_ext;
    wire [7:0] rd_data_render, cur_data;
    wire [MEM_AW-1:0] rd_addr_render = use_ext ? rd_addr_ext : rd_addr_int;

    wave_ram #(.DEPTH(MEM_DEPTH), .AW(MEM_AW)) u_ram (
        .clk(clk), .rst_n(rst_n),
        .wr_en(wr_en), .wr_data(din), .wr_addr(wr_addr),
        .rd_addr(rd_addr_render),  .rd_data(rd_data_render),
        .rd_addr2(cursor_rd_addr), .rd_data2(cur_data)
    );

    wire [9:0] trig_px_show = captured ? trig_px : 10'd999;
    wire [11:0] rgb_int, rgb_ext;
    wire [11:0] rgb = use_ext ? rgb_ext : rgb_int;

    wave_render #(
        .STEP(STEP_INT), .NSAMP(640/STEP_INT),
        .DEPTH(MEM_DEPTH), .AW(MEM_AW)
    ) u_wave_int (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(disp_base), .trig_px(trig_px_show),
        .cursor_x(cursor_x), .hold(captured),
        .rd_data(rd_data_render), .rd_addr(rd_addr_int),
        .rgb(rgb_int)
    );

    wave_render_x #(
        .STEP(1), .NSAMP(640),
        .DEPTH(MEM_DEPTH), .AW(MEM_AW)
    ) u_wave_ext (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(disp_base), .trig_px(trig_px_show),
        .cursor_x(cursor_x), .hold(captured),
        .rd_data(rd_data_render), .rd_addr(rd_addr_ext),
        .rgb(rgb_ext)
    );

    //=================================================================
    // 7.5) 外部频率测量（100ms 闸门；3 位拨码选择测哪一路 ext_in）
    //=================================================================
    // 2 级同步 freq_sel，并检测变化（切换通道时清一次计数，避免跨通道混测）
    reg [2:0] fs_s1, fs_s2, fs_d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin fs_s1 <= 3'd0; fs_s2 <= 3'd0; fs_d <= 3'd0; end
        else        begin fs_s1 <= freq_sel; fs_s2 <= fs_s1; fs_d <= fs_s2; end
    end
    wire fs_change = (fs_s2 != fs_d);
    wire freq_in   = ext_in[fs_s2];

    wire [16:0] fin_hz;
    wire [19:0] fin_bcd;

    freq_measure #(.CLK_HZ(100_000_000), .GATE_MS(100)) u_freq (
        .clk(clk), .rst_n(rst_n),
        .sig_in(freq_in), .restart(fs_change),
        .hz(fin_hz), .bcd(fin_bcd)
    );

    //=================================================================
    // 8) VGA 文字：TW=xx Fs=xxxkHz T=-123us Fin=xxxxxHz（叠在底部空白区）
    //=================================================================
    // 游标相对触发点的时间：t_us = |cursor_samp - offset| * Ts(us)
    //   offset 是触发样点在窗口内的索引（内置 0/8/15，外部 0/320/639）
    wire signed [10:0] t_diff = {1'b0, cursor_samp} - {1'b0, offset};
    wire neg    = t_diff[10];
    wire [9:0]  mag   = neg ? (~t_diff[9:0] + 1'b1) : t_diff[9:0];

    // 第 1 拍：寄存器化符号与幅值，截断"减法+取反"这条组合链
    reg neg_r;
    reg [9:0] mag_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin neg_r <= 1'b0; mag_r <= 10'd0; end
        else        begin neg_r <= neg;  mag_r <= mag; end
    end

    // 第 2 拍：移位相加 ×{10,20,50}（不写 '*'，避免 DSP），再寄存
    wire [15:0] m16 = {6'd0, mag_r};
    wire [15:0] m10 = (m16 << 3) + (m16 << 1);                       // *10
    wire [15:0] m20 = (m16 << 4) + (m16 << 2);                       // *20
    wire [15:0] m50 = (m16 << 5) + (m16 << 4) + (m16 << 1);          // *50
    wire [15:0] t_us = (fs_khz == 16'd100) ? m10 :
                       (fs_khz == 16'd50)  ? m20 : m50;   // max 639*50 = 31950
    reg [15:0] t_us_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) t_us_r <= 16'd0;
        else        t_us_r <= t_us;
    end

    // 5 位 BCD（对寄存后的 t_us_r 做，组合结果再寄存一拍）
    wire [3:0]  b0 = t_us_r % 10;
    wire [15:0] q1 = t_us_r / 10;
    wire [3:0]  b1 = q1 % 10;
    wire [15:0] q2 = q1 / 10;
    wire [3:0]  b2 = q2 % 10;
    wire [15:0] q3 = q2 / 10;
    wire [3:0]  b3 = q3 % 10;
    wire [3:0]  b4 = q3 / 10;

    reg [19:0] bcd_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) bcd_r <= 20'd0;
        else        bcd_r <= {b4, b3, b2, b1, b0};
    end

    wire        text_on;
    wire [11:0] text_color;

    text_overlay_freq u_text (
        .pixel_x(pix_x), .pixel_y(pix_y),
        .trigger_word(trigger_word), .fs_khz(fs_khz),
        .neg(neg_r),
        .t4(bcd_r[19:16]), .t3(bcd_r[15:12]), .t2(bcd_r[11:8]),
        .t1(bcd_r[7:4]),   .t0(bcd_r[3:0]),
        .fin_bcd(fin_bcd), .use_ext(use_ext), .freq_sel(fs_s2),
        .text_on(text_on), .text_color(text_color)
    );

    wire [11:0] rgb_final = text_on ? text_color : rgb;

    //=================================================================
    // 9) 输出
    //=================================================================
    assign vga_r = rgb_final[11:8];
    assign vga_g = rgb_final[7:4];
    assign vga_b = rgb_final[3:0];

    assign led           = cur_data;
    assign led_capturing = capturing;
    assign led_captured  = captured;
    assign led_hold      = captured;

endmodule
