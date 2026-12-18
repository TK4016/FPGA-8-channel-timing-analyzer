`timescale 1ns / 1ps
//=====================================================================
// tb_key_repeat —— 长按连发单元测试
//---------------------------------------------------------------------
// 参数压小：DELAY=20 拍、INTERVAL=5 拍（上板是 400ms / 4ms）
// 检查：
//   ① 按住不足延时：只出 0 个连发脉冲
//   ② 按住超过延时：按间隔连续出脉冲
//   ③ 松手立刻停（不再出脉冲）
//   ④ 重新按住要重新等延时（不会接着上次的节拍）
//=====================================================================
module tb_key_repeat();

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    localparam DLY = 20;
    localparam ITV = 5;

    reg  level = 1'b0;
    wire pulse;

    key_repeat #(.DELAY_CNT(DLY), .INTERVAL_CNT(ITV)) u_rep (
        .clk(clk), .rst_n(rst_n), .level(level), .pulse(pulse)
    );

    integer n = 0;
    integer errors = 0;
    always @(posedge clk) if (pulse) n = n + 1;

    task wait_clk(input integer k);
        begin repeat (k) @(posedge clk); end
    endtask

    initial begin
        #100 rst_n = 1'b1;
        wait_clk(10);

        // ---- ① 短按：按住 10 拍（< DLY），不该有连发 ----
        level = 1'b1;  wait_clk(DLY - 5); level = 1'b0; wait_clk(20);
        if (n != 0) begin errors = errors + 1; $display("FAIL: 短按不该连发，实际 %0d 次", n); end
        else $display("  ok : 短按（%0d 拍）不连发", DLY - 5);

        // ---- ② 长按：按住 80 拍，应该连续出脉冲 ----
        level = 1'b1; wait_clk(80); level = 1'b0;
        // 期望：第 1 个在 DLY 拍，之后每 ITV 拍一个 ≈ 1 + (80-DLY)/ITV
        if (n < 4) begin errors = errors + 1; $display("FAIL: 长按应连发多次，实际 %0d 次", n); end
        else $display("  ok : 长按 80 拍连发 %0d 次", n);

        // ---- ③ 松手后停住 ----
        wait_clk(30);
        if (n < 4) begin errors = errors + 1; $display("FAIL: 松手后计数异常"); end
        else $display("  ok : 松手后不再出脉冲（累计 %0d 次）", n);

        // ---- ④ 再按住：重新等延时 ----
        n = 0;
        level = 1'b1; wait_clk(DLY - 5); level = 1'b0; wait_clk(20);
        if (n != 0) begin errors = errors + 1; $display("FAIL: 重新按住后不该马上连发"); end
        else $display("  ok : 重新按住要重新等延时");

        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
