`timescale 1ns / 1ps
//=====================================================================
// top_merged —— 合并版：T5 拨码运行时选择 strict / unstrict
//---------------------------------------------------------------------
//   strict_dip (T5) = 0 : 宽松（内置源非 one-hot 回落 0x80）
//   strict_dip (T5) = 1 : 严格（内置源非 one-hot 原样比较，永不触发）
//
// 其它管脚与 top_strict / top_unstrict 完全一致；内部仍只有一个
// top_ext_core 实例，不复制 BRAM。T5 模式变化会走 trigger_word 的
// 稳定检测，等 10ms 确认后同时更新触发字/模式并 restart。
//=====================================================================
module top_merged #(
    parameter ZERO_TO_80         = 1'b1,
    parameter USE_EXT_DEFAULT    = 1'b0,
    parameter STEP_INT           = 40,
    parameter ROLL_FRAMES        = 4,
    parameter AUTO_HOLD_CNT      = 10_000_000,
    parameter KEY_DEBOUNCE_CNT   = 999_999,
    parameter KEY_PRESS_LEVEL    = 1'b1,
    parameter KEY_REPEAT_DELAY   = 40_000_000,
    parameter KEY_REPEAT_INTERVAL= 400_000,
    parameter TW_RESTART_CNT     = 999_999,
    parameter DIV_100K           = 1000,
    parameter DIV_50K            = 2000,
    parameter DIV_20K            = 5000
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,
    input  wire       strict_dip,
    input  wire       key_mode,
    input  wire       key_left,
    input  wire       key_right,
    input  wire       key_src,
    input  wire       key_clk,
    input  wire       dip_cont,
    input  wire [7:0] ext_in,
    input  wire [2:0] freq_sel,    // 测频通道选择：V4/R3/T3 = bit2/1/0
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

    top_ext_core #(
        .TRIG_STRICT (1'b0),       // 编译期不强制，交给 strict_dip
        .ZERO_TO_80  (ZERO_TO_80),
        .USE_EXT_DEFAULT(USE_EXT_DEFAULT),
        .STEP_INT(STEP_INT), .ROLL_FRAMES(ROLL_FRAMES),
        .AUTO_HOLD_CNT(AUTO_HOLD_CNT),
        .KEY_DEBOUNCE_CNT(KEY_DEBOUNCE_CNT), .KEY_PRESS_LEVEL(KEY_PRESS_LEVEL),
        .KEY_REPEAT_DELAY(KEY_REPEAT_DELAY), .KEY_REPEAT_INTERVAL(KEY_REPEAT_INTERVAL),
        .TW_RESTART_CNT(TW_RESTART_CNT),
        .DIV_100K(DIV_100K), .DIV_50K(DIV_50K), .DIV_20K(DIV_20K)
    ) u_core (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(strict_dip),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .key_src(key_src), .key_clk(key_clk), .dip_cont(dip_cont),
        .ext_in(ext_in), .freq_sel(freq_sel),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

endmodule
