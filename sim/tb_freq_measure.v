`timescale 1ns / 1ps
//=====================================================================
// tb_freq_measure —— freq_measure 自检（25kHz 方波，1ms 闸门）
//   期望：hz = 25000，bcd = 20'h25000
//=====================================================================
module tb_freq_measure;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg sig_in = 1'b0;

    wire [16:0] hz;
    wire [19:0] bcd;
    integer errors = 0;

    always #5 clk = ~clk;          // 100 MHz

    // 25 kHz 方波：半周期 20us = 2000 个 100MHz 周期
    integer half = 0;
    always @(posedge clk) begin
        if (!rst_n) begin
            half   <= 0;
            sig_in <= 1'b0;
        end else if (half == 1999) begin
            half   <= 0;
            sig_in <= ~sig_in;
        end else begin
            half <= half + 1;
        end
    end

    freq_measure #(.CLK_HZ(100_000_000), .GATE_MS(1)) dut (
        .clk(clk), .rst_n(rst_n), .sig_in(sig_in), .restart(1'b0),
        .hz(hz), .bcd(bcd)
    );

    initial begin
        rst_n = 1'b0;
        #200;
        rst_n = 1'b1;

        // 1ms 闸门 = 100000 拍 = 1ms；等 2.5ms，跨过两个闸门并完成 BCD 转换
        #2_500_000;

        if (hz !== 17'd25000) begin
            $display("FAIL: hz = %0d (expect 25000)", hz);
            errors = errors + 1;
        end
        if (bcd !== 20'h25000) begin
            $display("FAIL: bcd = %h (expect 25000)", bcd);
            errors = errors + 1;
        end
        if (errors == 0)
            $display(">>> PASS: freq_measure hz=25000 bcd=25000");
        else
            $display(">>> FAIL: errors=%0d", errors);
        $finish;
    end
endmodule
