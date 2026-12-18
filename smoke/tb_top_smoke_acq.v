`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke_acq —— 验证真实采集链路：触发 → 640 点 → 冻结 → 换触发字重采
//---------------------------------------------------------------------
// DIV=4 加速：640 点 × 4 拍 = 2560 拍 ≈ 25.6µs，等 60µs 足够。
// sw 用 one-hot；RESTART_CNT 压到 20 拍，方便测"换触发字自动重采"。
//=====================================================================
module tb_top_smoke_acq();

    reg        clk = 0, rst_n = 0;
    reg  [7:0] sw = 8'h80;      // 丝印最左 SW0（经 XDC 反序后是 sw[7]）→ 翻转后 one-hot
    reg        key_mode = 0, key_left = 0, key_right = 0;
    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    top_smoke_acq #(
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

    function integer pc(input [7:0] x);
        integer i;
        begin
            pc = 0;
            for (i = 0; i < 8; i = i + 1) pc = pc + x[i];
        end
    endfunction

    integer errors = 0;

    initial begin
        #100 rst_n = 1;

        // 等采集完成（~26µs）
        #60000;
        $display("acq1 : captured=%b hold=%b capturing=%b led=%b",
                 led_captured, led_hold, led_capturing, led);
        if (led_captured !== 1'b1) begin $display(">>> FAIL : 未捕获"); errors = errors + 1; end
        if (led_hold !== 1'b1)     begin $display(">>> FAIL : hold=0"); errors = errors + 1; end
        if (pc(led) != 1)          begin $display(">>> FAIL : led 非 one-hot"); errors = errors + 1; end

        // 换触发字 → 应自动 restart 并重新捕获
        sw = 8'h40;
        #60000;
        $display("acq2 : captured=%b hold=%b led=%b", led_captured, led_hold, led);
        if (led_captured !== 1'b1) begin $display(">>> FAIL : 换触发字后未重新捕获"); errors = errors + 1; end
        if (pc(led) != 1)          begin $display(">>> FAIL : led 非 one-hot"); errors = errors + 1; end

        if (errors == 0) $display(">>> PASS : 采集链路（触发→640点→冻结→换字重采）正常");
        else             $display(">>> FAIL : %0d 处错误", errors);
        $finish;
    end

endmodule
