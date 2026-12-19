`timescale 1ns / 1ps
//=====================================================================
// top —— 顶层（只做连线，不放任何逻辑）
//---------------------------------------------------------------------
// 功能：把数据通路（top_shift_ram）、显示侧（vga_timing / wave_render /
//       cursor_ctrl）、按键消抖（key_debounce）全部例化并接起来。
// 顶层铁律：顶层只"接线"，不写逻辑。每个功能都封装在子模块里。
//=====================================================================
module top #(
    parameter DIV = 1000,              // 移位分频比（仿真时用 4 加速，上板用 1000）
    parameter KEY_PRESS_LEVEL = 1'b1,  // 通用按键按下时的电平：EGO1 = 1（高有效）
    parameter KEY_DEBOUNCE_CNT = 999_999, // 消抖计数：10ms@100MHz（仿真可改小）
    parameter STEP = 40,                  // 渲染密度：1 个样点占几列（wave_render 用）
    parameter KEY_REPEAT_DELAY = 40_000_000,    // 长按多久开始连发：400ms@100MHz
    parameter KEY_REPEAT_INTERVAL = 400_000,    // 连发间隔：4ms → 250 步/秒
    // ---- 下面三个统一由 src\trigger_word.v 使用（拨码 → 触发字 的全部口径）----
    parameter TRIG_REVERSE = 1'b0,      // 1 = 拨码位序翻转（对齐丝印）；xdc 改顺位后必须回 0
    parameter TRIG_STRICT  = 1'b0,      // 1 = 非 one-hot 不回落（只给对照实验用）
    parameter RESTART_CNT  = 999_999    // 拨码稳定多少拍算"换了触发字"（10ms@100MHz）
)(
    input  wire       clk,          // 100MHz 系统时钟
    input  wire       rst_n,        // 专用复位键 S6/P15（低有效）
    input  wire [7:0] sw,           // 8 个拨码开关 = 触发字 TW
    input  wire       key_mode,     // 触发位置切换按键（EGO1：按下=1）
    input  wire       key_left,     // 游标左移按键（EGO1：按下=1）
    input  wire       key_right,    // 游标右移按键（EGO1：按下=1）
    output wire       vga_hs,       // VGA 行同步
    output wire       vga_vs,       // VGA 场同步
    output wire [3:0] vga_r,        // VGA 红
    output wire [3:0] vga_g,        // VGA 绿
    output wire [3:0] vga_b,        // VGA 蓝
    output wire [7:0] led,          // 8 个 LED：游标处 8 路电平
    output wire       led_capturing,// 状态灯：采集中
    output wire       led_captured, // 状态灯：已捕获
    output wire       led_hold      // 状态灯：冻结
);

    // ---- 1) 按键消抖：物理按键 → 干净的单拍脉冲（+ 长按电平）----
    // PRESS_LEVEL 从顶层参数传下去，板子换了/按键极性变了只改一处。
    wire mode_pulse, left_pulse, right_pulse;
    wire left_level,  right_level;
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_mode
        (.clk(clk), .rst_n(rst_n), .key_in(key_mode),  .key_out(mode_pulse));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_left
        (.clk(clk), .rst_n(rst_n), .key_in(key_left),  .key_out(left_pulse),
         .key_level(left_level));
    key_debounce #(.CNT_MAX(KEY_DEBOUNCE_CNT), .PRESS_LEVEL(KEY_PRESS_LEVEL)) u_d_right
        (.clk(clk), .rst_n(rst_n), .key_in(key_right), .key_out(right_pulse),
         .key_level(right_level));

    // ---- 1a) 游标"长按连发"：按住不放就一直走 ----
    // 短按还是 1 像素一格（精细定位）；按住 400ms 后每 4ms 发一个脉冲
    //（≈250 px/s，横穿一屏约 2.6s），方便把游标快速挪到别处。
    // 模式键不连发：它只有三个档位，连发会一路转圈。
    wire left_rep, right_rep;
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_left
        (.clk(clk), .rst_n(rst_n), .level(left_level),  .pulse(left_rep));
    key_repeat #(.DELAY_CNT(KEY_REPEAT_DELAY), .INTERVAL_CNT(KEY_REPEAT_INTERVAL)) u_rep_right
        (.clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep));

    // 首按脉冲 + 连发脉冲 → 都当成"移一格"
    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    // ---- 1b) 拨码 → 触发字 / 自动重采：全部收在 src\trigger_word.v ----
    // 这几段（两级同步 + one-hot 回落 + 拨码稳定→restart）原来在 top.v、
    // smoke\top_smoke_acq.v、smoke\top_smoke_led.v 里各抄了一份，已经漂移
    // （有没有位序翻转、判翻转前还是翻转后的值，三处各不相同）。
    // 现在只留一个模块，三个顶层改成"传参数"，口径只在一处定义。
    //   TRIG_REVERSE：拨码位序要不要翻（EGO1.xdc 现在是反序，0 = 沿用现状）
    //   TRIG_STRICT ：非 one-hot 是否回落 0x80（1 只给"真假采集"对照实验用）
    wire [7:0] trigger_word;   // 触发字 → trigger_compare
    wire [7:0] sw_sync;        // 同步后的原始拨码（调试/自检用，别拿它当触发字）
    wire       sw_onehot;      // 拨码是否恰好一位为 1（调试用）
    wire       restart;        // 触发字变了 → 重新采集（1 拍脉冲）

    trigger_word #(
        .REVERSE    (TRIG_REVERSE),
        .STRICT     (TRIG_STRICT),
        .RESTART_CNT(RESTART_CNT)
    ) u_tw (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(1'b0),
        .tw(trigger_word), .sw_sync(sw_sync),
        .one_hot(sw_onehot), .restart(restart)
    );

    // ---- 2) 游标控制：左右脉冲 → 游标列号 ----
    wire [9:0] cursor_x;
    cursor_ctrl u_cursor (
        .clk(clk), .rst_n(rst_n),
        .left(left_step), .right(right_step),   // 首按 + 长按连发
        .cursor_x(cursor_x)
    );

    // ---- 3) VGA 时序：产生像素坐标 + 像素使能 + 同步 ----
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    // ---- 4) 数据通路（队友的采集核心）：造信号 → 触发 → 存 RAM ----
    // 【触发字有效性】只有 one-hot 的拨码才是有效触发字（shift_gen 是 walking-1，
    //   非 one-hot 永不命中 → captured 恒 0 → 一直自由滚写 → 100kHz 反复覆盖 RAM，
    //   屏幕上是"帧率/采样率不同步"的混叠花屏，而不是正常波形）。
    //   这个回落逻辑现在统一在 src\trigger_word.v 里（TRIG_STRICT 参数控制），
    //   本文件不再自己判一次。

    // 【游标 LED 的关键换算】屏幕上 1 个样点占 STEP 列，所以"游标那一列的样点序号"
    //   是 cursor_x/STEP（0~15），而不是 cursor_x 本身（0~639）。
    //   top_shift_ram 内部按 rd_addr2 = start_addr + cursor_x 取数，
    //   所以这里必须把"像素列"换算成"样点序号"再喂给它；否则 8 个 LED
    //   显示的是屏幕右侧 40 倍远处的样点，与游标竖线下的波形对不上。
    // 【为什么要打一拍】cursor_x/40 是"除以常数"，综合出来是一条 11 级的长组合路径
    //   （实测 8.9ns，直接把 WNS 从 2.856ns 压到 0.132ns）。这里先寄存一拍再送进
    //   top_shift_ram，把"除法"和"加 start_addr"拆到两个时钟周期，时序立刻宽松。
    //   代价只是 LED 比按键晚 1 拍更新（25ns），肉眼完全看不出来。
    // 【为什么用同步复位】cursor_samp 直接（经 start_addr 相加）驱动 BRAM 的读地址脚，
    //   异步复位会让 Vivado 报 REQP-1840（复位期间地址脚乱跳、可能读坏内容，且不参与
    //   静态时序分析）。改成同步复位后地址只在时钟沿上变，DRC 就干净了；功能不变。
    reg [9:0] cursor_samp;                      // 像素列 → 样点序号（0~15），寄存 1 拍
    always @(posedge clk) begin
        if (!rst_n) cursor_samp <= 10'd0;
        else        cursor_samp <= cursor_x / STEP;
    end

    wire [9:0] start_addr, trig_px, rd_addr_render, wr_addr;
    wire [7:0] cur_data, rd_data_render;
    wire       hold, capturing, captured;
    top_shift_ram #(.DIV(DIV)) u_shift (
        .clk(clk), .rst_n(rst_n),
        .trigger_word(trigger_word), // 拨码 → trigger_word.v（非 one-hot 按参数回落 0x80）
        .restart(restart),            // 触发字变了 → 重新采集
        .cursor_x(cursor_samp),       // 传"样点序号"，不是像素列（见上面的说明）
        .mode_pulse(mode_pulse),      // 触发位置切换
        .rd_addr_render(rd_addr_render),
        .start_addr(start_addr), .trig_px(trig_px),
        .cur_data(cur_data), .rd_data_render(rd_data_render),
        .hold(hold), .wr_addr(wr_addr),
        .capturing(capturing), .captured(captured)
    );

    // ---- 5) 波形渲染：从 RAM 取数 → 画方波/游标/触发线 → rgb ----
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

    // ---- 6) 输出 ----
    assign vga_r = rgb[11:8];   // 12 位色拆成 R/G/B 各 4 位
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];
    assign led           = cur_data;   // 8 个 LED = 游标处 8 路电平（题目要求）
    assign led_capturing = capturing;
    assign led_captured  = captured;
    assign led_hold      = hold;

endmodule
