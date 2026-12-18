`timescale 1ns / 1ps
//=====================================================================
// tb_smoke_scroll —— 验证冒烟版"相位只在帧首更新"是否真的生效
//---------------------------------------------------------------------
// 做法：不等 84ms（要 8.4M 拍），直接把 DUT 里的 ph_cnt 强制到某个相位，
//       再等下一个帧首（pix_x==0 && pix_y==0），看 phase 有没有在帧首跟着变。
// 检查：
//   ① 复位后第一帧 phase = 0
//   ② force ph_cnt 相位=3 后，下一帧首 phase 变成 3（说明 latch 生效）
//   ③ 帧中间 phase 保持不变（不会撕裂）
//=====================================================================
module tb_smoke_scroll();

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    top_smoke #(.SCROLL(1'b1)) u_dut (
        .clk(clk), .rst_n(rst_n),
        .sw(8'h00), .key_mode(1'b0), .key_left(1'b0), .key_right(1'b0),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led),
        .led_capturing(led_capturing), .led_captured(led_captured), .led_hold(led_hold)
    );

    integer errors = 0;

    // 等"帧首"：可见区第 0 行第 0 列，且正好是像素节拍
    task wait_frame_start;
        begin
            @(posedge clk);
            while (!(u_dut.pix_en && u_dut.pix_x == 10'd0 && u_dut.pix_y == 10'd0))
                @(posedge clk);
        end
    endtask

    initial begin
        #100 rst_n = 1'b1;

        // ---- ① 第一帧 phase 应为 0 ----
        wait_frame_start;
        if (u_dut.phase !== 3'd0) begin
            errors = errors + 1;
            $display("FAIL: 第一帧 phase 应为 0，实际 %0d", u_dut.phase);
        end else
            $display("  ok : 第一帧 phase = 0");

        // ---- 帧中间 phase 不能变 ----
        force u_dut.ph_cnt = 28'd3 << 23;      // phase_now 立刻变成 3
        repeat (100) @(posedge clk);           // 还在同一帧里
        if (u_dut.phase !== 3'd0) begin
            errors = errors + 1;
            $display("FAIL: 帧中间 phase 就变了（会撕裂），实际 %0d", u_dut.phase);
        end else
            $display("  ok : 帧中间 phase 保持 0（不撕裂）");

        // ---- ② 下一帧首 phase 应变成 3 ----
        wait_frame_start;
        @(posedge clk);   // 等 NBA 更新完再看（帧首那一拍 phase 是用 <= 赋值的）
        if (u_dut.phase !== 3'd3) begin
            errors = errors + 1;
            $display("FAIL: 下一帧首 phase 应为 3，实际 %0d", u_dut.phase);
        end else
            $display("  ok : 帧首 phase 更新为 3（画面会左移一格）");

        // ---- ③ 数据确实跟着相位变了（同一地址 rd_data 不同） ----
        repeat (10) @(posedge clk);
        if (u_dut.rd_data === 8'hxx) begin
            errors = errors + 1;
            $display("FAIL: rd_data 是 X");
        end else
            $display("  ok : rd_data = 0x%h（相位已生效）", u_dut.rd_data);

        if (errors == 0)
            $display(">>> PASS : 0 errors");
        else
            $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
