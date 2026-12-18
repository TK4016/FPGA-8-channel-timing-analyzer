`timescale 1ns / 1ps
//=====================================================================
// tb_top —— 整机仿真：数据通路 + 显示侧 + 按键消抖全接上一起跑
//---------------------------------------------------------------------
// 仿真参数：DIV=4（移位 25MHz 加速）、KEY_DEBOUNCE_CNT=10（消抖 10 拍加速），
//           上板用默认 DIV=1000 / 999_999。
// 检查：
//   ① 触发捕获后冻结：led_captured=1、led_hold=1
//   ② VGA 在跑：hsync 有低脉冲、rgb 有非黑像素
//   ③ 按键端到端：模式键 → trig_px 0→320→639；游标短按 ±1、长按连发、松手停
//                          游标右键 → cursor_x+1，左键 → cursor_x-1
//=====================================================================
module tb_top();

    reg        clk, rst_n;
    reg  [7:0] sw;
    reg        key_mode, key_left, key_right;
    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    top #(.DIV(4), .KEY_DEBOUNCE_CNT(10), .KEY_REPEAT_DELAY(40), .KEY_REPEAT_INTERVAL(10)) u_top (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    initial clk = 0;
    always #5 clk = ~clk;          // 100MHz

    integer errors = 0;
    integer nonblack = 0;
    integer hs_low = 0;
    integer cur0 = 0;

    // ---- 游标 LED 的期望地址 ----
    // 屏幕上 1 个样点占 40 列，所以游标那一列的样点序号 = cursor_x/40，
    // 读地址应为 start_addr + cursor_x/40（环形回绕）。
    // 如果误传了 cursor_x（像素列），地址会偏 40 倍，LED 就和游标下的波形对不上。
    wire [9:0]  cur_samp_x   = u_top.cursor_x / 40;
    wire [10:0] cur_sum_x    = {1'b0, u_top.u_shift.start_addr} + {1'b0, cur_samp_x};
    wire [9:0]  exp_cur_addr = (cur_sum_x >= 11'd640) ? (cur_sum_x - 11'd640)
                                                      : cur_sum_x[9:0];

    // rgb 非黑像素计数（组合输出，每拍采样）
    always @(posedge clk) begin
        if ({vga_r, vga_g, vga_b} != 12'h000)
            nonblack = nonblack + 1;
        if (vga_hs == 1'b0)
            hs_low = hs_low + 1;
    end

    // 按一次键：拉高 20 拍（> 2 级同步 + 10 拍消抖），再松开
    task press_mode;
        begin
            key_mode = 1'b1; repeat (20) @(posedge clk);
            key_mode = 1'b0; repeat (20) @(posedge clk);
        end
    endtask
    task press_right;
        begin
            key_right = 1'b1; repeat (20) @(posedge clk);
            key_right = 1'b0; repeat (20) @(posedge clk);
        end
    endtask
    task press_left;
        begin
            key_left = 1'b1; repeat (20) @(posedge clk);
            key_left = 1'b0; repeat (20) @(posedge clk);
        end
    endtask

    initial begin
        rst_n = 0; sw = 8'h04;
        // EGO1 通用按键：松开=0、按下=1（高有效）。这里保持"松开"
        key_mode = 1'b0; key_left = 1'b0; key_right = 1'b0;
        #100 rst_n = 1;

        #50000;   // 50us：DIV=4 下 640 点=25.6us，足够捕获完并冻结

        $display("led_captured=%b  led_capturing=%b  led_hold=%b  led=0x%h",
                 led_captured, led_capturing, led_hold, led);
        if (led_captured !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: led_captured 应为 1");
        end
        if (led_hold !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: led_hold 应为 1");
        end

        $display("rgb 非黑像素计数 = %0d，hsync 低电平计数 = %0d", nonblack, hs_low);
        if (nonblack == 0) begin
            errors = errors + 1;
            $display("FAIL: 没有波形输出（rgb 全黑）");
        end
        if (hs_low == 0) begin
            errors = errors + 1;
            $display("FAIL: hsync 没拉低（VGA 时序没跑）");
        end

        // ---- 触发字 one-hot 回落：非 one-hot 拨码也必须能触发 ----
        if (u_top.trigger_word !== 8'h04) begin
            errors = errors + 1;
            $display("FAIL: sw=0x04 时 trigger_word 应 0x04，实际 0x%h", u_top.trigger_word);
        end
        sw = 8'h00; repeat (5) @(posedge clk);   // 非 one-hot → 应回落 0x80
        if (u_top.trigger_word !== 8'h80) begin
            errors = errors + 1;
            $display("FAIL: sw=0 时 trigger_word 应回落 0x80，实际 0x%h", u_top.trigger_word);
        end else
            $display("  ok : 触发字 one-hot 回落（sw=0 -> 0x80）");
        sw = 8'h04; repeat (5) @(posedge clk);

        // ---- 按键端到端：模式键切触发位置 ----
        if (u_top.u_shift.trig_px !== 10'd0) begin
            errors = errors + 1;
            $display("FAIL: 复位后 trig_px 应为 0，实际 %0d", u_top.u_shift.trig_px);
        end
        press_mode;   // 左 → 中
        if (u_top.u_shift.trig_px !== 10'd320) begin
            errors = errors + 1;
            $display("FAIL: 按一次模式键后 trig_px 应为 320，实际 %0d", u_top.u_shift.trig_px);
        end else
            $display("  ok : 模式键 0 -> 320");
        press_mode;   // 中 → 右
        if (u_top.u_shift.trig_px !== 10'd639) begin
            errors = errors + 1;
            $display("FAIL: 按两次模式键后 trig_px 应为 639，实际 %0d", u_top.u_shift.trig_px);
        end else
            $display("  ok : 模式键 320 -> 639");

        // ---- 按键端到端：游标左右 ----
        cur0 = u_top.cursor_x;
        press_right;
        if (u_top.cursor_x !== cur0 + 1) begin
            errors = errors + 1;
            $display("FAIL: 右键后 cursor_x 应 %0d，实际 %0d", cur0 + 1, u_top.cursor_x);
        end else
            $display("  ok : 游标右键 %0d -> %0d", cur0, u_top.cursor_x);

        press_left;
        if (u_top.cursor_x !== cur0) begin
            errors = errors + 1;
            $display("FAIL: 左键后 cursor_x 应回 %0d，实际 %0d", cur0, u_top.cursor_x);
        end else
            $display("  ok : 游标左键回到 %0d", cur0);

        // ---- 长按连发：按住不放应该一直走 ----
        // 参数里把"首延时 40 拍 / 间隔 10 拍"压小了；按住 120 拍应当走很多格。
        begin : long_press
            integer x_before;
            integer moved;
            x_before = u_top.cursor_x;
            key_left = 1'b1; repeat (120) @(posedge clk); key_left = 1'b0;
            repeat (20) @(posedge clk);
            moved = x_before - u_top.cursor_x;
            if (moved < 4) begin
                errors = errors + 1;
                $display("FAIL: 长按左键应连发多格，实际只走了 %0d 格", moved);
            end else
                $display("  ok : 长按左键连发 %0d 格（%0d -> %0d）",
                         moved, x_before, u_top.cursor_x);

            // 松手后必须立刻停住
            x_before = u_top.cursor_x;
            repeat (100) @(posedge clk);
            if (u_top.cursor_x !== x_before) begin
                errors = errors + 1;
                $display("FAIL: 松手后游标还在动（%0d -> %0d）", x_before, u_top.cursor_x);
            end else
                $display("  ok : 松手后游标停住（%0d）", x_before);
        end

        // ---- 游标 8 LED 必须取"游标那一列下的样点"，不是 start_addr+cursor_x ----
        if (u_top.u_shift.cursor_rd_addr !== exp_cur_addr) begin
            errors = errors + 1;
            $display("FAIL: 游标读地址应为 start_addr+cursor_x/40=%0d，实际 %0d (cursor_x=%0d)",
                     exp_cur_addr, u_top.u_shift.cursor_rd_addr, u_top.cursor_x);
        end else
            $display("  ok : 游标 LED 地址 = start_addr+%0d 号样点（cursor_x=%0d）",
                     cur_samp_x, u_top.cursor_x);

        // 8 路自测源是 one-hot 走马灯，所以任一时刻 8 个 LED 必须只有 1 个亮
        if ((led != 8'h01) && (led != 8'h02) && (led != 8'h04) && (led != 8'h08) &&
            (led != 8'h10) && (led != 8'h20) && (led != 8'h40) && (led != 8'h80)) begin
            errors = errors + 1;
            $display("FAIL: 游标处 LED 应只有一个亮（one-hot），实际 0x%h", led);
        end else
            $display("  ok : 游标处 8 路灯 one-hot（0x%h）", led);

        if (errors == 0)
            $display(">>> PASS : 0 errors");
        else
            $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
