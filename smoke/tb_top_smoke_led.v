`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke_led —— 验证 top_smoke_led 的游标/触发线/LED 三点
//=====================================================================
module tb_top_smoke_led();

    reg        clk = 0, rst_n = 0;
    reg  [7:0] sw = 8'h80;
    reg        key_mode = 0, key_left = 0, key_right = 0;
    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    top_smoke_led #(
        .KEY_DEBOUNCE_CNT(10),      // 仿真：10 拍消抖
        .KEY_REPEAT_DELAY(100),     // 仿真：100 拍后开始连发（>短按 40+松开延迟 10，避免边界竞争）
        .KEY_REPEAT_INTERVAL(10)    // 仿真：每 10 拍一发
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

    integer colored = 0;
    always @(posedge clk)
        if (rst_n && (vga_r != 0 || vga_g != 0 || vga_b != 0))
            colored = colored + 1;

    initial begin
        #100 rst_n = 1;
        #100;

        $display("reset   : cursor_x=%0d trig_px=%0d led=%b", u_top.cursor_x, u_top.trig_px, led);
        if (u_top.cursor_x !== 10'd100) $display(">>> FAIL : cursor 复位应为 100");
        // 【sw 位序翻转后】sw=0x80 -> tw=0x01；cursor_samp=100/40=2
        //   led = rotate_right(0x01, 2) = 0x40
        if (led !== 8'h40)              $display(">>> FAIL : 复位后 led 应为 8'h40，实际 %b", led);

        // 按右键
        key_right = 1; #400; key_right = 0; #400;
        $display("right   : cursor_x=%0d led=%b", u_top.cursor_x, led);
        if (u_top.cursor_x !== 10'd101) $display(">>> FAIL : 右键后 cursor 应为 101");

        // 按左键
        key_left = 1; #400; key_left = 0; #400;
        $display("left    : cursor_x=%0d", u_top.cursor_x);
        if (u_top.cursor_x !== 10'd100) $display(">>> FAIL : 左键后 cursor 应回 100");

        // 按模式键 -> trig_px 0 -> 320
        key_mode = 1; #400; key_mode = 0; #400;
        $display("mode    : trig_px=%0d", u_top.trig_px);
        if (u_top.trig_px !== 10'd320) $display(">>> FAIL : 模式键后 trig_px 应为 320");

        // 状态灯
        $display("status  : capturing=%b captured=%b hold=%b", led_capturing, led_captured, led_hold);
        if (led_captured !== 1'b1 || led_hold !== 1'b1 || led_capturing !== 1'b0)
            $display(">>> FAIL : 状态灯应为 captured=1 hold=1 capturing=0");

        // 【默认波形】拨码全 0 时必须回落到走马灯 0x80：
        //   cursor_samp=2 -> led = rotate_right(0x80,2) = 0x20
        sw = 8'h00;
        #200;
        $display("sw=0    : led=%b", led);
        if (led !== 8'h20) $display(">>> FAIL : 拨码全 0 时 led 应为 8'h20（默认走马灯），实际 %b", led);

        // 【长按连发】按住右键 250 拍：debounce 1 次 + repeat 约 20 次 → cursor 应远超 101
        key_right = 1; #2500; key_right = 0; #300;
        $display("repeat  : cursor_x=%0d", u_top.cursor_x);
        if (u_top.cursor_x < 10'd110)
            $display(">>> FAIL : 长按连发无效（cursor=%0d，应 >=110）", u_top.cursor_x);

        // 看一段可视区有没有彩色
        #2000000;
        $display("colored = %0d", colored);
        if (colored <= 0) $display(">>> FAIL : 没有彩色像素");
        else              $display(">>> PASS : 游标/触发线/LED 基本通路正常");
        $finish;
    end

endmodule
