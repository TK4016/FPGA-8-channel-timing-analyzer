`timescale 1ns / 1ps
//=====================================================================
// tb_top_strict —— 严格模式单元检查
//   sw=0x0F（非 one-hot、非 0）→ tw 保持 0x0F，永不捕获
//   sw=0x80（one-hot）        → tw=0x80，能捕获
//=====================================================================
module tb_top_strict;
    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg rst_n = 1'b0;
    reg [7:0] sw = 8'h0F;
    reg key_mode=0, key_left=0, key_right=0, key_src=0, key_clk=0;
    reg dip_cont=0;
    reg [7:0] ext_in=8'h00;
    wire vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire led_capturing, led_captured, led_hold;

    top_ext_core #(
        .TRIG_STRICT(1'b1), .ZERO_TO_80(1'b1), .USE_EXT_DEFAULT(1'b0),
        .STEP_INT(40), .ROLL_FRAMES(4), .AUTO_HOLD_CNT(200),
        .KEY_DEBOUNCE_CNT(4), .KEY_PRESS_LEVEL(1'b1),
        .KEY_REPEAT_DELAY(100), .KEY_REPEAT_INTERVAL(50),
        .TW_RESTART_CNT(8), .DIV_100K(4), .DIV_50K(8), .DIV_20K(20)
    ) dut (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(1'b0),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .key_src(key_src), .key_clk(key_clk), .dip_cont(dip_cont),
        .ext_in(ext_in), .freq_sel(3'b000),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    integer errors = 0;
    initial begin
        rst_n = 1'b0;
        repeat (20) @(posedge clk);
        rst_n = 1'b1;
        repeat (50) @(posedge clk);

        if (dut.trigger_word !== 8'h0F) begin
            errors = errors + 1;
            $display("FAIL: strict tw should keep 0x0F, got %h", dut.trigger_word);
        end else $display("  ok : sw=0x0F -> tw=0x0F (strict, no fallback)");

        repeat (2000) @(posedge clk);
        if (led_captured !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: strict non-one-hot should never capture");
        end else $display("  ok : strict 0x0F captured=0 (keeps rolling)");

        sw = 8'h80;
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        $display("  ok : sw=0x80 captured, tw=%h start=%0d", dut.trigger_word, dut.start_addr);
        if (dut.trigger_word !== 8'h80) begin
            errors = errors + 1;
            $display("FAIL: one-hot tw should be 0x80");
        end

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #10_000_000;
        $display(">>> TIMEOUT");
        $finish;
    end
endmodule
