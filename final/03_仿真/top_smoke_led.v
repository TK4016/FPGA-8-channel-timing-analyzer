`timescale 1ns / 1ps
//=====================================================================
// top_smoke_led —— 冒烟版扩展：波形 + 白竖线(游标) + 橙竖线(触发) + 8 LED
//---------------------------------------------------------------------
// 目的（2026-11-21）：在 top_smoke 的基础上，把"LED 显示相关"的部件补齐，
//   专门用来验证：
//     ① 白竖线(游标)能左右移动；
//     ② 橙竖线(触发位置)能在 左/中/右 三处切换；
//     ③ 8 个通道 LED = 游标处 8 路电平（one-hot，随游标移动而换路）；
//     ④ 触发字(拨码 sw[7:0]) 改变时，波形相位跟着变（验证 sw 通路）。
//
// 数据源：仍然不用真 BRAM。假 RAM 的内容 = 触发字 tw 循环右移 s%8：
//     data(s) = rotate_right(tw, s%8)
//   于是窗口第 0 个样点 = 触发字本身（和真实"触发点落在窗口起点"一致），
//   拨码一换，整屏波形相位就平移，且 8 个 LED 也跟着换。
//
// 方向：右移（0x80→0x40→…→0x01），与原 shift_gen 一致。
// 运动：本版不自动滚动（真实设计里采满后就是冻结的），由拨码决定相位。
//
// 注意：本文件与 top_smoke.v 并列，互不覆盖；不进主线 build.tcl。
//=====================================================================
module top_smoke_led #(
    parameter STEP                = 40,
    parameter KEY_DEBOUNCE_CNT    = 999_999,   // 10ms @100MHz；仿真可改小
    parameter KEY_REPEAT_DELAY    = 40_000_000,// 按住 400ms 后开始连发
    parameter KEY_REPEAT_INTERVAL = 800_000    // 之后每 8ms 走 1px（125 px/s，约 5.1s 横穿一屏）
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
    // 0) 拨码两级同步（异步输入进同步域）
    //=================================================================
    reg [7:0] sw_s1, sw_s2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_s1 <= 8'd0;
            sw_s2 <= 8'd0;
        end else begin
            sw_s1 <= sw;
            sw_s2 <= sw_s1;
        end
    end
    // 【位序翻转】EGO1.xdc 里 sw[0]=R1=丝印SW7、sw[7]=P5=丝印SW0，与丝印反序；
    // 而 led[0]=D0 是丝印最左那颗。不翻转的话：拨丝印 SW7 → 亮 D0（镜像）。
    // 这里先把 sw 位序翻过来，让 tw[k] 对应丝印 SW(k)，于是 led[k]=D(k)，对齐。
    // 注意：如果以后把 EGO1.xdc 的 sw 改成与丝印一致，这里必须改回 tw = sw_s2。
    wire [7:0]  tw  = { sw_s2[0], sw_s2[1], sw_s2[2], sw_s2[3],
                        sw_s2[4], sw_s2[5], sw_s2[6], sw_s2[7] };

    // 【触发字有效性】只有"恰好一位为 1"的 one-hot 才算有效触发字（与真实设计一致：
    //   walking-1 永远只有一个 1，非 one-hot 的触发字永远不会触发）。
    //   全 0 / 非 one-hot 时回落到默认走马灯 0x80——否则拨码全 0 时数据全 0，
    //   屏幕只剩平的横线，看起来"默认没有波形"。
    wire        tw_onehot = (tw != 8'd0) && ((tw & (tw - 8'd1)) == 8'd0);
    wire [7:0]  tw_data   = tw_onehot ? tw : 8'h80;
    wire [15:0] tw2       = {tw_data, tw_data};   // 拼接 2 份，右移即"循环右移"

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
    // 2) 按键消抖（S2=模式、S3=游标左、S0=游标右）
    //    key_debounce 多一个 key_level 输出（消抖后的电平），喂给 key_repeat。
    //=================================================================
    wire mode_pulse, left_pulse, right_pulse;
    wire left_level, right_level;
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_mode
        (.clk(clk), .rst_n(rst_n), .key_in(key_mode),  .key_out(mode_pulse),  .key_level());
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_left
        (.clk(clk), .rst_n(rst_n), .key_in(key_left),  .key_out(left_pulse),  .key_level(left_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(1'b1)) u_d_right
        (.clk(clk), .rst_n(rst_n), .key_in(key_right), .key_out(right_pulse), .key_level(right_level));

    // ---- 2b) 长按连发：短按 1px 精细定位，按住就连续走 ----
    //    分工：key_debounce 负责"去抖 + 出一个按下脉冲"；
    //          key_repeat  只负责"按住多久 → 再补几个脉冲"；
    //          cursor_ctrl 只管"加/减 1"，不掺任何按键时间逻辑。
    wire left_rep, right_rep;
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_left
        (.clk(clk), .rst_n(rst_n), .level(left_level),  .pulse(left_rep));
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_right
        (.clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep));

    // 短按脉冲 + 连发脉冲，合成"走一步"脉冲
    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    //=================================================================
    // 3) 游标（白竖线）：左右脉冲 → cursor_x（复位 100）
    //=================================================================
    wire [9:0] cursor_x;
    cursor_ctrl u_cursor (
        .clk(clk), .rst_n(rst_n),
        .left(left_step), .right(right_step),
        .cursor_x(cursor_x)
    );

    //=================================================================
    // 4) 触发位置（橙竖线）：S2 循环 0 / 320 / 639
    //=================================================================
    reg [1:0] trig_mode;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            trig_mode <= 2'd0;
        else if (mode_pulse)
            trig_mode <= (trig_mode == 2'd2) ? 2'd0 : trig_mode + 1'b1;
    end
    wire [9:0] trig_px = (trig_mode == 2'd0) ? 10'd0 :
                         (trig_mode == 2'd1) ? 10'd320 : 10'd639;

    //=================================================================
    // 5) 假 RAM：同步读 1 拍，内容 = 触发字循环右移 s%8
    //=================================================================
    wire [9:0] rd_addr;
    wire [7:0] rd_data_comb = (tw2 >> rd_addr[2:0]) & 8'hFF;
    reg  [7:0] rd_data;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) rd_data <= 8'h80;
        else        rd_data <= rd_data_comb;
    end

    //=================================================================
    // 6) 渲染
    //=================================================================
    wire [11:0] rgb;
    wave_render #(.STEP(STEP)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(10'd0),
        .trig_px(trig_px),
        .cursor_x(cursor_x),
        .hold(1'b1),
        .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    //=================================================================
    // 7) 8 个 LED = 游标处样点的 8 路电平（与真实 top.v 同口径）
    //    游标列 → 样点序号：cursor_samp = cursor_x / STEP（先寄存 1 拍），
    //    再同步读 1 拍 → cur_data 比 cursor_x 晚 2 拍（和真实 BRAM 一致）。
    //=================================================================
    reg [9:0] cursor_samp;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cursor_samp <= 10'd0;
        else        cursor_samp <= cursor_x / STEP;
    end

    reg [7:0] cur_data;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cur_data <= 8'h80;
        else        cur_data <= (tw2 >> cursor_samp[2:0]) & 8'hFF;
    end
    assign led = cur_data;

    //=================================================================
    // 8) 状态灯：模拟"已采满冻结"——captured=1、hold=1、capturing=0
    //    → 板上应看到 D15(K3)+D13(L1) 亮，D14(M1) 灭。
    //=================================================================
    assign led_capturing = 1'b0;
    assign led_captured  = 1'b1;
    assign led_hold      = 1'b1;

    //=================================================================
    // 9) VGA 输出
    //=================================================================
    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

endmodule
