`timescale 1ns / 1ps
//=====================================================================
// top_smoke_acq —— 冒烟版第三级：把"假 RAM"换成【真实采集链路】
//---------------------------------------------------------------------
// 与 top_smoke_led 的唯一区别：数据源
//   top_smoke_led : 假 RAM（寄存器里按相位造 walking-1）
//   top_smoke_acq : top_shift_ram（内部 shift_gen → trigger_compare
//                   → capture_ctrl → wave_ram，真实 100kHz 采集 + BRAM）
//
// 显示 / 游标 / 橙线 / LED / 长按连发 全部与 top_smoke_led 完全一致，
// 所以只要对比两版上板现象，就能把"采集链路"单独隔离出来。
//
// 验证目标（对应赛题基本要求 2）：
//   拨一个 one-hot 触发字 → 8 路匹配 → 触发捕获 640 点 → 冻结 → 画面定格；
//   再拨另一个 one-hot → 自动 restart 重新捕获。
//=====================================================================
module top_smoke_acq #(
    parameter DIV                 = 1000,      // 移位分频：100MHz/1000 = 100kHz
    parameter STEP                = 40,
    parameter KEY_DEBOUNCE_CNT    = 999_999,
    parameter KEY_REPEAT_DELAY    = 40_000_000,
    parameter KEY_REPEAT_INTERVAL = 800_000,
    parameter STRICT              = 1'b0,       // 0=非 one-hot 回落 0x80（容错）；1=严格（永不触发）
    parameter RESTART_CNT         = 999_999    // 拨码稳定多久算"变触发字"（10ms）
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,
    input  wire       key_mode,
    input  wire       key_left,
    input  wire       key_right,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [7:0] led,
    output wire       led_capturing,
    output wire       led_captured,
    output wire       led_hold
);

    //=================================================================
    // 0) 拨码同步 + 位序翻转 + one-hot 回落（与 top_smoke_led 同一口径）
    //=================================================================
    reg [7:0] sw_s1, sw_s2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin sw_s1 <= 8'd0; sw_s2 <= 8'd0; end
        else begin sw_s1 <= sw; sw_s2 <= sw_s1; end
    end
    // 位序翻转：让 tw[k] 对应丝印 SW(k)
    wire [7:0] tw_raw = { sw_s2[0], sw_s2[1], sw_s2[2], sw_s2[3],
                          sw_s2[4], sw_s2[5], sw_s2[6], sw_s2[7] };
    // 只有恰好一位为 1 才算有效触发字；否则回落 0x80（否则永不触发）
    wire       tw_onehot = (tw_raw != 8'd0) && ((tw_raw & (tw_raw - 8'd1)) == 8'd0);
    // STRICT=0：非 one-hot 回落 0x80（容错，画面总能定格）
    // STRICT=1：不回落，非 one-hot 就永不触发（画面一直滚动，captured 灯灭）——
    //           这才是"真采集"和"假 RAM"最直观的区别。
    wire [7:0] trigger_word = (STRICT || tw_onehot) ? tw_raw : 8'h80;

    //=================================================================
    // 1) VGA 时序
    //=================================================================
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    //=================================================================
    // 2) 按键消抖 + 长按连发
    //=================================================================
    wire mode_pulse, left_pulse, right_pulse;
    wire left_level, right_level;
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_mode
        (.clk(clk), .rst_n(rst_n), .key_in(key_mode),  .key_out(mode_pulse),  .key_level());
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_left
        (.clk(clk), .rst_n(rst_n), .key_in(key_left),  .key_out(left_pulse),  .key_level(left_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_right
        (.clk(clk), .rst_n(rst_n), .key_in(key_right), .key_out(right_pulse), .key_level(right_level));

    wire left_rep, right_rep;
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_left
        (.clk(clk), .rst_n(rst_n), .level(left_level),  .pulse(left_rep));
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_right
        (.clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep));

    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    //=================================================================
    // 3) 游标（白竖线）
    //=================================================================
    wire [9:0] cursor_x;
    cursor_ctrl u_cursor (
        .clk(clk), .rst_n(rst_n),
        .left(left_step), .right(right_step),
        .cursor_x(cursor_x)
    );

    //=================================================================
    // 4) 拨码稳定 → restart（触发字变了就重新采集）
    //=================================================================
    reg [7:0]  sw_stable;
    reg [19:0] sw_cnt;
    reg        restart;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_stable <= 8'd0; sw_cnt <= 20'd0; restart <= 1'b0;
        end else begin
            restart <= 1'b0;
            if (sw_s2 == sw_stable)
                sw_cnt <= 20'd0;
            else if (sw_cnt == RESTART_CNT - 1) begin
                sw_cnt    <= 20'd0;
                sw_stable <= sw_s2;
                restart   <= 1'b1;
            end else
                sw_cnt <= sw_cnt + 1'b1;
        end
    end

    //=================================================================
    // 5) 游标像素列 → 样点序号（0~15），寄存 1 拍（与真实 top.v 一致）
    //=================================================================
    reg [9:0] cursor_samp;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cursor_samp <= 10'd0;
        else        cursor_samp <= cursor_x / STEP;
    end

    //=================================================================
    // 6) 【真实采集链路】top_shift_ram（内部 shift_gen/触发比较/capture_ctrl/wave_ram）
    //=================================================================
    wire [9:0] start_addr, trig_px, rd_addr_render, wr_addr;
    wire [7:0] cur_data, rd_data_render;
    wire       hold, capturing, captured;
    top_shift_ram #(.DIV(DIV)) u_shift (
        .clk(clk), .rst_n(rst_n),
        .trigger_word(trigger_word),
        .restart(restart),
        .cursor_x(cursor_samp),
        .mode_pulse(mode_pulse),
        .rd_addr_render(rd_addr_render),
        .start_addr(start_addr), .trig_px(trig_px),
        .cur_data(cur_data), .rd_data_render(rd_data_render),
        .hold(hold), .wr_addr(wr_addr),
        .capturing(capturing), .captured(captured)
    );

    //=================================================================
    // 7) 渲染
    //=================================================================
    wire [11:0] rgb;
    wave_render #(.STEP(STEP)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(start_addr), .trig_px(trig_px),
        .cursor_x(cursor_x), .hold(hold),
        .rd_data(rd_data_render), .rd_addr(rd_addr_render),
        .rgb(rgb)
    );

    //=================================================================
    // 8) 输出
    //=================================================================
    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

    assign led           = cur_data;   // 8 个 LED = 游标处（真实 RAM 读出的）8 路电平
    assign led_capturing = capturing;
    assign led_captured  = captured;
    assign led_hold      = hold;

endmodule

//=====================================================================
// top_smoke_acq_strict —— 同 top_smoke_acq，但 STRICT=1（【不加】one-hot 容错）
//---------------------------------------------------------------------
// 行为：
//   拨 one-hot 触发字 → 正常触发捕获 → captured(K3) 亮、画面定格；
//   拨非 one-hot（含全 0）→ 永不触发 → captured(K3) 灭、画面一直滚动/闪。
// 这正是"真采集"和"假 RAM"最直观的区别：
//   假 RAM：无论怎么拨，画面都静止、K3 恒亮（因为它根本没有捕获这回事）。
//=====================================================================
module top_smoke_acq_strict (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,
    input  wire       key_mode,
    input  wire       key_left,
    input  wire       key_right,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [7:0] led,
    output wire       led_capturing,
    output wire       led_captured,
    output wire       led_hold
);

    top_smoke_acq #(.STRICT(1'b1)) u_dut (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

endmodule
