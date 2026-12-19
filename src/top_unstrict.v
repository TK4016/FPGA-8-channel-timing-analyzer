`timescale 1ns / 1ps
//=====================================================================
// top_unstrict —— 宽松触发字版本（内置源非 one-hot 回落 0x80）
//---------------------------------------------------------------------
// 只给 top_ext_core 传参数，本身没有任何逻辑。
// 外部源行为与 top_strict 相同：外部直接用拨码原值做触发字。
//=====================================================================
module top_unstrict (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,
    input  wire       key_mode,
    input  wire       key_left,
    input  wire       key_right,
    input  wire       key_src,
    input  wire       key_clk,
    input  wire       dip_cont,
    input  wire [7:0] ext_in,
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
        .TRIG_STRICT (1'b0),
        .ZERO_TO_80  (1'b1),
        .USE_EXT_DEFAULT(1'b0)
    ) u_core (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(1'b0),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .key_src(key_src), .key_clk(key_clk), .dip_cont(dip_cont),
        .ext_in(ext_in), .freq_sel(3'b000),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

endmodule
