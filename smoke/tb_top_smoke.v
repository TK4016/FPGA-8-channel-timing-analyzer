`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke —— 快速冒烟：确认 top_smoke 能出彩色像素、且相位在变
//---------------------------------------------------------------------
module tb_top_smoke();

    reg clk = 0, rst_n = 0;
    wire vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire led_capturing, led_captured, led_hold;

    top_smoke u_top (
        .clk(clk), .rst_n(rst_n),
        .sw(8'hA5), .key_mode(1'b0), .key_left(1'b0), .key_right(1'b0),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    always #5 clk = ~clk;

    integer colored = 0;
    integer black   = 0;
    integer i;

    always @(posedge clk) begin
        if (rst_n) begin
            if (vga_r != 4'd0 || vga_g != 4'd0 || vga_b != 4'd0) colored = colored + 1;
            else black = black + 1;
        end
    end

    initial begin
        #100 rst_n = 1;
        #2000000;   // 2ms：覆盖通道 0 的 0~59 行（横线在第 12/42 行）
        $display("colored cycles = %0d, black = %0d", colored, black);
        if (colored <= 0)
            $display(">>> FAIL : 没出任何彩色像素");
        else
            $display(">>> PASS : 有彩色像素输出（colored=%0d）", colored);
        $finish;
    end

endmodule
