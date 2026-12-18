`timescale 1ns / 1ps
//=====================================================================
// tb_top_shift_ram —— 数据通路整链仿真（自检）
// 验证：触发捕获能冻结(captured=1)、三种触发位置 trig_px=0/320/639
// 注意：原 tb 的 trigger_word=8'h7f 永远匹配不上走马灯，已改成 0x04。
//=====================================================================
module tb_top_shift_ram();

    reg        clk, rst_n;
    reg  [7:0] trigger_word;
    reg  [9:0] cursor_x;
    reg        mode_pulse;
    reg  [9:0] rd_addr_render;

    wire [7:0] sig_out;
    wire [9:0] wr_addr;
    wire       capturing, captured;
    wire [9:0] start_addr;
    wire [9:0] trig_px;
    wire [7:0] cur_data;
    wire [7:0] rd_data_render;
    wire       hold;

    top_shift_ram #(.DIV(4)) uut (
        .clk(clk), .rst_n(rst_n), .trigger_word(trigger_word),
        .cursor_x(cursor_x), .mode_pulse(mode_pulse), .restart(1'b0),
        .rd_addr_render(rd_addr_render),
        .start_addr(start_addr), .trig_px(trig_px),
        .cur_data(cur_data), .rd_data_render(rd_data_render),
        .hold(hold), .sig_out(sig_out), .wr_addr(wr_addr),
        .capturing(capturing), .captured(captured)
    );

    initial clk = 0;
    always #5 clk = ~clk;            // 100MHz

    integer errors = 0;

    // 环形减法：a - d (mod 640)，用来算窗口起点
    function [9:0] sub640(input [9:0] a, input [9:0] d);
        begin
            sub640 = (a >= d) ? (a - d) : (a + 640 - d);
        end
    endfunction

    // 环形加法：a + d (mod 640)，用来算窗口内第 d 个样点的地址
    function [9:0] add640(input [9:0] a, input [9:0] d);
        begin
            add640 = (a + d >= 640) ? (a + d - 640) : (a + d);
        end
    endfunction

    initial begin
        rst_n = 0; trigger_word = 8'h04;   // one-hot，能匹配上走马灯
        cursor_x = 10'd100;
        mode_pulse = 0;
        rd_addr_render = 10'd0;
        #100 rst_n = 1;

        // DIV=4：移位周期 40ns，640 点 = 25.6us。等 40us 保证采完。
        #40000;

        $display("=== 检查点1：触发后应冻结 ===");
        $display("captured=%b capturing=%b hold=%b sig_out=0x%h",
                 captured, capturing, hold, sig_out);
        if (captured !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: captured 应为 1，实际 %b", captured);
        end
        if (hold !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: hold 应为 1，实际 %b", hold);
        end
        $display("trig_px=%0d start_addr=%0d wr_addr=%0d", trig_px, start_addr, wr_addr);

        // ---- 触发点对齐检查：窗口前 3 个样点必须是 0x04 -> 0x02 -> 0x01 ----
        // 硬断言（以前只打印，改出错也不报 FAIL）：
        //   window[0] = 触发字 0x04  → "无 ±1 样点偏差"的判据
        //   window[1]/[2] = 0x02/0x01 → 锁住走马灯右移方向
        rd_addr_render = start_addr;
        #10; $display("window[0] @addr%0d = 0x%h (触发值 0x04 应在此)", start_addr, rd_data_render);
        if (rd_data_render !== 8'h04) begin
            errors = errors + 1;
            $display("FAIL: window[0] 应为触发字 0x04（无 ±1 偏差），实际 0x%h", rd_data_render);
        end
        rd_addr_render = start_addr + 10'd1;
        #10; $display("window[1] @addr%0d = 0x%h", start_addr + 10'd1, rd_data_render);
        if (rd_data_render !== 8'h02) begin
            errors = errors + 1;
            $display("FAIL: window[1] 应为 0x02（走马灯右移），实际 0x%h", rd_data_render);
        end
        rd_addr_render = start_addr + 10'd2;
        #10; $display("window[2] @addr%0d = 0x%h", start_addr + 10'd2, rd_data_render);
        if (rd_data_render !== 8'h01) begin
            errors = errors + 1;
            $display("FAIL: window[2] 应为 0x01，实际 0x%h", rd_data_render);
        end

        // 模式1（中）→ trig_px 应为 320
        mode_pulse = 1; #10 mode_pulse = 0; #200;
        $display("=== 检查点2：模式1(中) trig_px 应为 320 ===");
        $display("trig_px=%0d start_addr=%0d", trig_px, start_addr);
        if (trig_px !== 10'd320) begin
            errors = errors + 1;
            $display("FAIL: trig_px 应为 320，实际 %0d", trig_px);
        end
        // 中模式：窗口起点 = 触发地址 - 8 个样点；窗口第 8 个样点才是触发字
        if (start_addr !== sub640(wr_addr, 10'd8)) begin
            errors = errors + 1;
            $display("FAIL: 中模式 start_addr 应为 wr_addr-8=%0d，实际 %0d",
                     sub640(wr_addr, 10'd8), start_addr);
        end
        rd_addr_render = add640(start_addr, 10'd8);
        #10;
        if (rd_data_render !== 8'h04) begin
            errors = errors + 1;
            $display("FAIL: 中模式窗口第 8 个样点应为 0x04，实际 0x%h", rd_data_render);
        end

        // 模式2（右）→ trig_px 应为 639
        mode_pulse = 1; #10 mode_pulse = 0; #200;
        $display("=== 检查点3：模式2(右) trig_px 应为 639 ===");
        $display("trig_px=%0d start_addr=%0d", trig_px, start_addr);
        if (trig_px !== 10'd639) begin
            errors = errors + 1;
            $display("FAIL: trig_px 应为 639，实际 %0d", trig_px);
        end
        // 右模式：窗口起点 = 触发地址 - 15 个样点；窗口第 15 个样点才是触发字
        if (start_addr !== sub640(wr_addr, 10'd15)) begin
            errors = errors + 1;
            $display("FAIL: 右模式 start_addr 应为 wr_addr-15=%0d，实际 %0d",
                     sub640(wr_addr, 10'd15), start_addr);
        end
        rd_addr_render = add640(start_addr, 10'd15);
        #10;
        if (rd_data_render !== 8'h04) begin
            errors = errors + 1;
            $display("FAIL: 右模式窗口第 15 个样点应为 0x04，实际 0x%h", rd_data_render);
        end

        // 模式0（左）→ trig_px 应为 0
        mode_pulse = 1; #10 mode_pulse = 0; #200;
        $display("=== 检查点4：模式0(左) trig_px 应为 0 ===");
        $display("trig_px=%0d start_addr=%0d", trig_px, start_addr);
        if (trig_px !== 10'd0) begin
            errors = errors + 1;
            $display("FAIL: trig_px 应为 0，实际 %0d", trig_px);
        end

        if (errors == 0)
            $display(">>> PASS : 0 errors");
        else
            $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
