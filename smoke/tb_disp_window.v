`timescale 1ns / 1ps
//=====================================================================
// tb_disp_window —— 单独验 disp_window（不需要 VGA，几百拍就跑完）
//   1) hold=0：每 ROLL_FRAMES 个 frame_start，base 前进 1 个样点
//   2) hold=0：base 在一帧之内不变（frame_start 之间不动）
//   3) hold=1：下一个 frame_start 时 base 立刻变成 start_addr
//   4) 回卷：base 到 639 后回到 0
//=====================================================================
module tb_disp_window;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg        rst_n = 1'b0;
    reg        frame_start = 1'b0;
    reg        hold = 1'b0;
    reg [9:0]  start_addr = 10'd100;

    wire [9:0] base;

    disp_window #(.DEPTH(640), .ROLL_FRAMES(4)) dut (
        .clk(clk), .rst_n(rst_n),
        .frame_start(frame_start), .hold(hold),
        .start_addr(start_addr), .base(base)
    );

    integer errors = 0;
    integer i, f, b, prev;

    // 打一个 frame_start 脉冲（后面跟足够的空闲拍，模拟帧间隔）
    task frame;
        begin
            @(posedge clk); frame_start <= 1'b1;
            @(posedge clk); frame_start <= 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    initial begin
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (3) @(posedge clk);

        // ---- 1) hold=0：每 4 帧 +1 ----
        prev = base;
        for (f = 0; f < 8; f = f + 1) begin
            frame;
            $display("frame %0d: base=%0d (prev=%0d)", f, base, prev);
            if (base !== prev) begin
                if (((base - prev + 640) % 640) != 1) begin
                    errors = errors + 1;
                    $display("FAIL: 一帧内 base 跳了 %0d（应 0 或 1）", (base - prev + 640) % 640);
                end
            end
            prev = base;
        end
        // 8 帧、每 4 帧 +1 → 应该正好 +2
        if (base !== 10'd2) begin
            errors = errors + 1;
            $display("FAIL: 8 帧后 base 应为 2，实际 %0d", base);
        end else
            $display("  ok : 8 帧滚了 2 个样点（每 4 帧 1 个）");

        // ---- 2) 帧间不变 ----
        b = base;
        repeat (200) @(posedge clk);
        if (base !== b[9:0]) begin
            errors = errors + 1;
            $display("FAIL: 没有 frame_start 时 base 变了（%0d -> %0d）", b, base);
        end else
            $display("  ok : 帧间 base 不变（%0d）", base);

        // ---- 3) hold=1：下个帧首立刻切到 start_addr ----
        hold = 1'b1;
        start_addr = 10'd500;
        frame;
        if (base !== 10'd500) begin
            errors = errors + 1;
            $display("FAIL: hold=1 时 base 应为 start_addr=500，实际 %0d", base);
        end else
            $display("  ok : hold=1 → base=start_addr=500（冻结窗口）");

        // ---- 4) 回卷 ----
        hold = 1'b0;
        repeat (4) @(posedge clk);
        // 快速跑到 638：直接连着打 4*640 帧太慢，这里改成 force 一下 base
        force dut.base = 10'd638;
        repeat (2) @(posedge clk);
        release dut.base;
        repeat (8) frame;                  // 每 4 帧 +1，8 帧足够走 638 → 639 → 0（fcnt 相位未知）
        if (base > 10'd2) begin
            errors = errors + 1;
            $display("FAIL: 回卷失败，base=%0d", base);
        end else
            $display("  ok : 回卷正常（638 → %0d，已经绕回）", base);

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
