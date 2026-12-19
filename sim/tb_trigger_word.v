`timescale 1ns / 1ps
//=====================================================================
// tb_trigger_word —— 拨码稳定字 / restart 门控单元检查
//---------------------------------------------------------------------
// 检查：
//   1) 复位后 sw_stable 还没确认时 restart 保持高（压住采集）
//   2) 8 拍稳定后 tw=sw，restart 释放
//   3) 短暂的过渡 one-hot 不改变 tw，但 restart 会被拉高压住采集
//   4) 真正换字稳定后 tw 更新，并产生 restart 脉冲
//=====================================================================
module tb_trigger_word;
    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg rst_n = 1'b0;
    reg [7:0] sw = 8'h03;          // 非独热
    wire [7:0] tw;
    wire [7:0] sw_sync;
    wire one_hot;
    wire restart;

    trigger_word #(
        .REVERSE    (1'b0),
        .STRICT     (1'b1),
        .ZERO_TO_80 (1'b0),
        .RESTART_CNT(8)
    ) dut (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(1'b0),
        .tw(tw), .sw_sync(sw_sync), .one_hot(one_hot), .restart(restart)
    );

    integer errors = 0;

    initial begin
        rst_n = 1'b0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;

        // 复位后还没确认稳定字：restart 必须高
        repeat (3) @(posedge clk);
        if (restart !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: restart should stay high before first stable word");
        end

        // 等 sw_s2 稳定 8 拍后应接受 0x03
        repeat (20) @(posedge clk);
        if (tw !== 8'h03 || sw_sync !== 8'h03) begin
            errors = errors + 1;
            $display("FAIL: stable word not accepted, tw=%h sw_sync=%h", tw, sw_sync);
        end else $display("  ok : startup stable word 0x03 accepted");
        if (restart !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: restart should release after stable word accepted");
        end

        // 短暂经过 one-hot 0x01：tw 不变，restart 拉高
        sw = 8'h01;
        wait (dut.sw_s2 == 8'h01);
        #1;
        if (restart !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: restart should be high on transitional 0x01");
        end
        if (tw !== 8'h03) begin
            errors = errors + 1;
            $display("FAIL: tw changed on transitional 0x01: %h", tw);
        end
        sw = 8'h03;
        wait (dut.sw_s2 == 8'h03);
        #1;
        if (restart !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: restart should release after returning to stable 0x03");
        end
        if (tw !== 8'h03) begin
            errors = errors + 1;
            $display("FAIL: tw should stay 0x03, got %h", tw);
        end else $display("  ok : transient 0x01 did not change tw");

        // 真正换字到 0x05：稳定后 tw=0x05，并产生 restart
        sw = 8'h05;
        wait (dut.sw_s2 == 8'h05);
        repeat (7) @(posedge clk);
        if (tw !== 8'h03) begin
            errors = errors + 1;
            $display("FAIL: tw changed before RESTART_CNT");
        end
        wait (tw === 8'h05);
        #1;
        if (restart !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL: restart should still be high on the acceptance cycle");
        end
        wait (restart === 1'b0);
        #1;
        if (tw !== 8'h05) begin
            errors = errors + 1;
            $display("FAIL: tw should be 0x05 after restart release, got %h", tw);
        end else $display("  ok : stable change 0x05 accepted with restart");

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #100_000;
        $display(">>> TIMEOUT");
        $finish;
    end
endmodule
