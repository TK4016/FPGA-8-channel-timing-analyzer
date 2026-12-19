`timescale 1ns / 1ps
//=====================================================================
// tb_top_merged —— top_merged 的 T5 运行期模式切换自检
//---------------------------------------------------------------------
//   strict_dip = 1 : 严格（sw=0x0F 非独热 → 永不捕获）
//   strict_dip = 0 : 宽松（非独热回落 0x80 → 能捕获）
// 同时验证上电时 T5 已为 1 的情况：不能在稳定确认前误捕获。
//=====================================================================
module tb_top_merged;
    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg        rst_n = 1'b0;
    reg  [7:0] sw = 8'h0F;          // 非独热
    reg        strict_dip = 1'b1;   // 上电先严格
    reg        key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0;
    reg        key_src = 1'b0, key_clk = 1'b0;
    reg        dip_cont = 1'b0;
    reg  [7:0] ext_in = 8'h00;

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;
    wire        led_capturing, led_captured, led_hold;

    top_merged #(
        .ZERO_TO_80         (1'b1),
        .USE_EXT_DEFAULT    (1'b0),
        .STEP_INT           (40),
        .ROLL_FRAMES        (4),
        .AUTO_HOLD_CNT      (200),
        .KEY_DEBOUNCE_CNT   (4),
        .KEY_PRESS_LEVEL    (1'b1),
        .KEY_REPEAT_DELAY   (100),
        .KEY_REPEAT_INTERVAL(50),
        .TW_RESTART_CNT     (8),
        .DIV_100K           (4),
        .DIV_50K            (8),
        .DIV_20K            (20)
    ) dut (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(strict_dip),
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

        // 上电 T5=1、非独热 0x0F：等待稳定+填历史后仍不应捕获
        repeat (4000) @(posedge clk);
        if (led_captured !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: strict mode captured non-one-hot 0x0F at startup");
        end else begin
            $display("  ok : startup strict mode keeps rolling for 0x0F");
        end

        // T5=0：切宽松，应该回落 0x80 并捕获
        strict_dip = 1'b0;
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        if (dut.u_core.trigger_word !== 8'h80) begin
            errors = errors + 1;
            $display("FAIL: T5=0 should fallback to 0x80, tw=%h",
                     dut.u_core.trigger_word);
        end else begin
            $display("  ok : T5=0 unstrict captured, tw=0x80");
        end

        // T5=1：切严格，已捕获的 0x0F 应被清掉并保持滚动
        strict_dip = 1'b1;
        wait (led_captured === 1'b0);
        repeat (3000) @(posedge clk);
        if (led_captured !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: after T5=1, 0x0F should stay rolling");
        end else begin
            $display("  ok : T5=1 clears old capture and keeps rolling");
        end

        // 再切回宽松，应重新捕获
        strict_dip = 1'b0;
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        $display("  ok : T5=0 recaptured after switching back");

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
