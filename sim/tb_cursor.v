`timescale 1ns / 1ps
//=====================================================================
// tb_cursor —— 游标控制专项（按键 → 消抖 → 长按连发 → 游标移动）
//---------------------------------------------------------------------
// 与顶层 top_ext_core 的接线一致：key_debounce → key_repeat → cursor_ctrl。
// 覆盖：
//   ① 复位后 cursor_x = 100
//   ② 短按 right +1 / left -1
//   ③ 长按 right 连发（仿真加速 DELAY=100 / INTERVAL=50）
//   ④ 松手即停（release 后不再变化）
//   ⑤ 左边界 0：按住 left 到底停住，不溢出
//   ⑥ 右边界 639：按住 right 到底停住，不溢出
//=====================================================================
module tb_cursor;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg        rst_n     = 1'b0;
    reg        key_left  = 1'b0;
    reg        key_right = 1'b0;

    wire       left_pulse,  right_pulse;
    wire       left_level,  right_level;
    wire       left_rep,    right_rep;
    wire [9:0] cursor_x;

    key_debounce #(.CNT_MAX(4), .PRESS_LEVEL(1'b1)) u_d_left (
        .clk(clk), .rst_n(rst_n), .key_in(key_left),
        .key_out(left_pulse), .key_level(left_level)
    );
    key_debounce #(.CNT_MAX(4), .PRESS_LEVEL(1'b1)) u_d_right (
        .clk(clk), .rst_n(rst_n), .key_in(key_right),
        .key_out(right_pulse), .key_level(right_level)
    );

    key_repeat #(.DELAY_CNT(100), .INTERVAL_CNT(50)) u_rep_left (
        .clk(clk), .rst_n(rst_n), .level(left_level), .pulse(left_rep)
    );
    key_repeat #(.DELAY_CNT(100), .INTERVAL_CNT(50)) u_rep_right (
        .clk(clk), .rst_n(rst_n), .level(right_level), .pulse(right_rep)
    );

    wire left_step  = left_pulse  | left_rep;
    wire right_step = right_pulse | right_rep;

    cursor_ctrl u_cursor (
        .clk(clk), .rst_n(rst_n),
        .left(left_step), .right(right_step),
        .cursor_x(cursor_x)
    );

    integer errors = 0;
    reg [9:0] x1, x2;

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

    initial begin
        rst_n = 1'b0;
        repeat (20) @(posedge clk);
        rst_n = 1'b1;
        repeat (10) @(posedge clk);

        // ① 复位初值
        if (cursor_x !== 10'd100) begin
            errors = errors + 1; $display("FAIL: reset cursor_x=%0d", cursor_x);
        end else $display("1) reset -> 100");

        // ② 短按 right +1 / left -1
        press_right;
        if (cursor_x !== 10'd101) begin
            errors = errors + 1; $display("FAIL: press right -> %0d", cursor_x);
        end else $display("2) short right -> 101");

        press_left;
        if (cursor_x !== 10'd100) begin
            errors = errors + 1; $display("FAIL: press left -> %0d", cursor_x);
        end else $display("2) short left -> 100");

        // ③ 长按 right 连发
        key_right = 1'b1;
        repeat (320) @(posedge clk);
        key_right = 1'b0;
        repeat (20) @(posedge clk);
        if (cursor_x < 10'd104) begin
            errors = errors + 1; $display("FAIL: long press -> %0d", cursor_x);
        end else $display("3) long right -> %0d", cursor_x);

        // ④ 松手即停
        repeat (50) @(posedge clk);
        x1 = cursor_x;
        repeat (200) @(posedge clk);
        x2 = cursor_x;
        if (x1 !== x2) begin
            errors = errors + 1; $display("FAIL: release should stop (%0d -> %0d)", x1, x2);
        end else $display("4) release stops at %0d", x2);

        // ⑤ 左边界 0
        key_left = 1'b1;
        repeat (6000) @(posedge clk);
        key_left = 1'b0;
        repeat (20) @(posedge clk);
        if (cursor_x !== 10'd0) begin
            errors = errors + 1; $display("FAIL: left boundary -> %0d", cursor_x);
        end else begin
            press_left;
            if (cursor_x !== 10'd0) begin
                errors = errors + 1; $display("FAIL: left overflow -> %0d", cursor_x);
            end else $display("5) left boundary 0 (no underflow)");
        end

        // ⑥ 右边界 639
        key_right = 1'b1;
        repeat (33000) @(posedge clk);
        key_right = 1'b0;
        repeat (20) @(posedge clk);
        if (cursor_x !== 10'd639) begin
            errors = errors + 1; $display("FAIL: right boundary -> %0d", cursor_x);
        end else begin
            press_right;
            if (cursor_x !== 10'd639) begin
                errors = errors + 1; $display("FAIL: right overflow -> %0d", cursor_x);
            end else $display("6) right boundary 639 (no overflow)");
        end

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
