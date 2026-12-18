`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke_acq_strict —— 验证"严格版"：非 one-hot 永不触发
//   one-hot     → captured=1（能捕获）
//   非 one-hot  → captured=0（不捕获，画面应滚动）
//   再回 one-hot → captured=1（重新捕获）
//=====================================================================
module tb_top_smoke_acq_strict();

    reg        clk = 0, rst_n = 0;
    reg  [7:0] sw = 8'h80;
    reg        key_mode = 0, key_left = 0, key_right = 0;
    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    top_smoke_acq #(
        .STRICT(1'b1),              // 严格版：非 one-hot 永不触发
        .DIV(4),
        .KEY_DEBOUNCE_CNT(10),
        .KEY_REPEAT_DELAY(100),
        .KEY_REPEAT_INTERVAL(10),
        .RESTART_CNT(20)
    ) u_top (
        .clk(clk), .rst_n(rst_n),
        .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    always #5 clk = ~clk;

    integer errors = 0;

    initial begin
        #100 rst_n = 1;

        // one-hot：应捕获
        #60000;
        $display("onehot(0x80) : captured=%b hold=%b", led_captured, led_hold);
        if (led_captured !== 1'b1) begin $display(">>> FAIL : one-hot 应捕获"); errors = errors + 1; end

        // 非 one-hot：应【不】捕获（严格版不回落）
        sw = 8'h0F;
        #60000;
        $display("non-onehot(0x0F): captured=%b hold=%b", led_captured, led_hold);
        if (led_captured !== 1'b0) begin $display(">>> FAIL : 非 one-hot 不应捕获（应保持 0）"); errors = errors + 1; end

        // 再回 one-hot：应重新捕获
        sw = 8'h80;
        #60000;
        $display("back onehot(0x80): captured=%b hold=%b", led_captured, led_hold);
        if (led_captured !== 1'b1) begin $display(">>> FAIL : 回 one-hot 后应重新捕获"); errors = errors + 1; end

        if (errors == 0) $display(">>> PASS : 严格版（非 one-hot 永不触发）正常");
        else             $display(">>> FAIL : %0d 处错误", errors);
        $finish;
    end

endmodule
