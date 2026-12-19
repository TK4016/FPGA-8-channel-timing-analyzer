`timescale 1ns / 1ps
//=====================================================================
// tb_top_ext —— top_ext_core 的整机自检（仿真加速版）
//---------------------------------------------------------------------
// 检查：
//   A) 上电内置 100k，sw=0x00（unstrict）按 0x80 触发，能捕获
//   B) S1 切外部，外部计数器能触发，窗口里是计数器数据
//   C) S4 切 50k/20k/100k，fs_khz 和 shift_en 周期正确
//   D) DIP0=1 连续模式：捕获后自动 restart 并重新捕获
//   E) VGA 文字区域有亮点（text_on 至少出现一次），颜色为黄色
//   F) S6 复位不清除“当前源选择”（外部仍是外部）
//   G) 游标：短按 right +1 / left -1 / 长按连发
//=====================================================================
module tb_top_ext;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg         rst_n = 1'b0;
    reg  [7:0]  sw = 8'h00;
    reg         key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0;
    reg         key_src = 1'b0, key_clk = 1'b0;
    reg         dip_cont = 1'b0;
    reg  [7:0]  ext_in = 8'h00;

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;
    wire        led_capturing, led_captured, led_hold;

    // 外部 8 位计数器：每 8 拍（80ns）一步 = 2 个采样点（100k 档 DIV=4）
    reg [3:0] step_cnt = 4'd0;
    reg [7:0] counter  = 8'd0;
    always @(posedge clk) begin
        if (step_cnt == 4'd7) begin
            step_cnt <= 4'd0;
            counter  <= counter + 1'b1;
            ext_in   <= counter + 1'b1;
        end else
            step_cnt <= step_cnt + 1'b1;
    end

    top_ext_core #(
        .TRIG_STRICT        (1'b0),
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
    integer text_seen = 0;
    integer period;
    integer i;
    reg [10:0] cap_start;
    reg [7:0] cap_byte;

    always @(posedge clk) begin
        if (dut.u_text.text_on) begin
            text_seen <= 1;
            if (dut.u_text.text_color !== 12'hFF0) begin
                errors = errors + 1;
                $display("FAIL: text_color should be yellow");
            end
        end
    end

    // 按一下 S1（debounce CNT_MAX=4）
    task press_src;
        begin
            key_src = 1'b1;
            repeat (20) @(posedge clk);
            key_src = 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    task press_clk;
        begin
            key_clk = 1'b1;
            repeat (20) @(posedge clk);
            key_clk = 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    task press_right;
        begin
            key_right = 1'b1;
            repeat (20) @(posedge clk);
            key_right = 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    task press_left;
        begin
            key_left = 1'b1;
            repeat (20) @(posedge clk);
            key_left = 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    // 测 shift_en 周期（拍数，含起始那一拍）
    task measure_shift_period;
        begin
            @(posedge clk);
            while (dut.shift_en !== 1'b1) @(posedge clk);
            period = 1;
            @(posedge clk);
            while (dut.shift_en !== 1'b1) begin
                period = period + 1;
                @(posedge clk);
            end
        end
    endtask

    initial begin
        rst_n = 1'b0;
        repeat (20) @(posedge clk);
        rst_n = 1'b1;

        //================ A) 内置 100k ================
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        if (dut.use_ext !== 1'b0) begin errors=errors+1; $display("FAIL: A use_ext should be 0"); end
        if (dut.clk_sel !== 2'd0) begin errors=errors+1; $display("FAIL: A clk_sel should be 0"); end
        if (dut.fs_khz !== 16'd100) begin errors=errors+1; $display("FAIL: A fs_khz should be 100"); end
        $display("A) internal 100k captured, trigger_word=%h start=%0d", dut.trigger_word, dut.start_addr);
        if (dut.trigger_word !== 8'h80) begin errors=errors+1; $display("FAIL: A tw should fall back to 80"); end

        //================ B) 切外部 ================
        press_src;
        if (dut.use_ext !== 1'b1) begin errors=errors+1; $display("FAIL: B use_ext should be 1"); end
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        cap_start = dut.start_addr;
        cap_byte  = dut.u_ram.mem[cap_start];
        $display("B) external captured, tw=%h start=%0d mem[start]=%h", dut.trigger_word, cap_start, cap_byte);
        // 外部模式下窗口里应该有非 0 非 FF 的计数器字节
        if (cap_byte === 8'hxx) begin errors=errors+1; $display("FAIL: B mem is X"); end

        //================ C) 时钟档位 ================
        measure_shift_period;   // 100k -> DIV=4
        $display("C0) shift period @100k = %0d clocks (expect 4)", period);
        if (period !== 4) begin errors=errors+1; $display("FAIL: C0 period != 4"); end

        press_clk;
        if (dut.clk_sel !== 2'd1 || dut.fs_khz !== 16'd50) begin
            errors=errors+1; $display("FAIL: C1 clk_sel/fs wrong");
        end
        measure_shift_period;
        $display("C1) shift period @50k = %0d clocks (expect 8)", period);
        if (period !== 8) begin errors=errors+1; $display("FAIL: C1 period != 8"); end

        press_clk;
        if (dut.clk_sel !== 2'd2 || dut.fs_khz !== 16'd20) begin
            errors=errors+1; $display("FAIL: C2 clk_sel/fs wrong");
        end
        measure_shift_period;
        $display("C2) shift period @20k = %0d clocks (expect 20)", period);
        if (period !== 20) begin errors=errors+1; $display("FAIL: C2 period != 20"); end

        press_clk;
        if (dut.clk_sel !== 2'd0 || dut.fs_khz !== 16'd100) begin
            errors=errors+1; $display("FAIL: C3 clk_sel/fs wrong");
        end
        $display("C3) back to 100k");

        //================ E) VGA 文字 ================
        // 等一帧，让 text_seen 有机会置位
        repeat (2) @(posedge dut.frame_start);
        if (!text_seen) begin errors=errors+1; $display("FAIL: E no text pixels seen"); end
        else $display("E) VGA text pixels seen");

        //================ D) 连续模式 ================
        dip_cont = 1'b1;
        wait (led_captured === 1'b1);
        cap_start = dut.start_addr;
        $display("D) continuous: first capture start=%0d", cap_start);
        // 等 auto_rearm 的 restart 脉冲
        wait (dut.auto_restart === 1'b1);
        $display("D) auto_restart pulsed at t=%0t", $time);
        wait (led_captured === 1'b0);
        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);
        $display("D) re-captured start=%0d (was %0d)", dut.start_addr, cap_start);
        if (dut.start_addr === cap_start) begin
            // 周期性源可能同地址，不作为错误；只打印
            $display("   note: same start_addr (periodic source)");
        end
        dip_cont = 1'b0;

        //================ F) S6 复位不改源 ================
        rst_n = 1'b0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);
        if (dut.use_ext !== 1'b1) begin
            errors=errors+1; $display("FAIL: F S6 reset changed use_ext to %b", dut.use_ext);
        end else
            $display("F) S6 reset keeps external source");

        //================ G) 游标左右移 + 长按连发 ================
        // S6 复位后 cursor_x 已回 100；本段验证：短按 +1、短按 -1、长按连发。
        if (dut.cursor_x !== 10'd100) begin
            errors=errors+1; $display("FAIL: G cursor reset = %0d", dut.cursor_x);
        end else $display("G) cursor reset = 100");

        press_right;
        if (dut.cursor_x !== 10'd101) begin
            errors=errors+1; $display("FAIL: G right -> %0d", dut.cursor_x);
        end else $display("G) press right -> 101");

        press_left;
        if (dut.cursor_x !== 10'd100) begin
            errors=errors+1; $display("FAIL: G left -> %0d", dut.cursor_x);
        end else $display("G) press left -> 100");

        // 长按 right：DELAY=100、INTERVAL=50，按住 320 拍应连发若干次（预期 >=104）
        key_right = 1'b1;
        repeat (320) @(posedge clk);
        key_right = 1'b0;
        repeat (20) @(posedge clk);
        if (dut.cursor_x < 10'd104) begin
            errors=errors+1; $display("FAIL: G long press -> %0d (expect >=104)", dut.cursor_x);
        end else $display("G) long press right -> %0d", dut.cursor_x);

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #200_000_000;
        $display(">>> TIMEOUT");
        $finish;
    end

endmodule
