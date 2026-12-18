`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke_roll —— 验证"滚动显示"的三件事
//   1) 一帧之内 base（窗口起点）不变 → 不会出现竖向撕裂
//   2) 每 FRAMES_PER_SAMPLE 帧 base 只前进 1 个样点（帧同步采样）
//   3) 每个像素的读地址都落在 base..base+NSAMP-1 内（窗口没错位）
// 注：一帧 = 800x525 像素 x 4 拍 ≈ 1.68M 拍，本 tb 跑 5 帧 ≈ 84ms。
//=====================================================================
module tb_top_smoke_roll;

    reg clk = 1'b0;
    always #5 clk = ~clk;              // 100MHz

    reg  rst_n = 1'b0;

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;

    localparam FPS = 4;                // 每 4 帧采 1 个点

    top_smoke_roll #(
        .STEP(40), .DEPTH(640), .NSAMP(16), .FRAMES_PER_SAMPLE(FPS)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led)
    );

    integer errors = 0;
    integer frame, b, off, ok, n;
    integer base_prev;

    // 等到下一个帧首（pix_x==0 && pix_y==0 那一拍之后）
    task wait_frame_start;
        begin
            @(posedge clk);
            while (!(dut.pix_en && dut.pix_x == 10'd0 && dut.pix_y == 10'd0))
                @(posedge clk);
            @(posedge clk);            // 这一拍 base 已经更新
        end
    endtask

    initial begin
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        base_prev = -1;

        for (frame = 0; frame < 5; frame = frame + 1) begin
            wait_frame_start;
            b = dut.base;
            $display("frame %0d: wr_addr=%0d  base=%0d  led=%h",
                     frame, dut.wr_addr, b, led);

            // ---- 1) 帧内 base 必须一动不动 ----
            for (n = 0; n < 3; n = n + 1) begin
                repeat (200000) @(posedge clk);
                if (dut.base !== b[9:0]) begin
                    errors = errors + 1;
                    $display("FAIL: 第 %0d 帧内 base 变了（%0d -> %0d）→ 会撕裂",
                             frame, b, dut.base);
                end
            end

            // ---- 2) 相邻帧：base 要么不变，要么正好 +1（每 FPS 帧才动一次）----
            if (base_prev >= 0) begin
                off = (b - base_prev + 640) % 640;
                if ((off != 0) && (off != 1)) begin
                    errors = errors + 1;
                    $display("FAIL: 相邻帧 base 前进了 %0d 个样点（应 0 或 1）", off);
                end
            end
            base_prev = b;
        end

        // ---- 3) 读地址必须落在显示窗口内 ----
        // 注意：pix_en 每 4 拍才有一个，所以这里按"有效像素"计数，不是按拍数
        ok = 0;
        n  = 0;
        while (n < 400) begin
            @(posedge clk);
            if (dut.pix_en && dut.disp_en) begin
                n  = n + 1;
                off = (dut.rd_addr - dut.base + 640) % 640;
                if (off < 16) ok = ok + 1;
            end
        end
        $display("窗口地址检查：%0d/400 个像素落在 base..base+15 内", ok);
        if (ok < 400) begin
            errors = errors + 1;
            $display("FAIL: 读地址跑出显示窗口");
        end

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #400000000;                    // 400ms 超时（约 24 帧）
        $display(">>> TIMEOUT");
        $finish;
    end

endmodule
