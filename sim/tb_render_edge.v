`timescale 1ns / 1ps
//=====================================================================
// tb_render_edge —— 验证"跳变竖线位置"（针对 walk-1 窄脉冲）
//---------------------------------------------------------------------
// 激励：rd_data = walking-1（0x80 >> (addr%8)），模拟自测源。
// 检查：CH0 的高电平出现在样点 7 和 15，所以竖线应出现在
//       281 / 321 / 601 列附近；旧版本会多出一条 361 列的悬空竖线。
// 只看第 20 行（通道 0 中部，只有竖线，没有横线）。
//=====================================================================
module tb_render_edge();

    reg        clk = 0, rst_n = 0;
    wire       pix_en, disp_en, hsync, vsync;
    wire [9:0] pix_x, pix_y, rd_addr;
    wire [11:0] rgb;
    reg  [7:0] rd_data = 0;

    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(hsync), .vsync(vsync),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    wave_render #(.STEP(40), .NSAMP(16)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(10'd0), .trig_px(10'd999), .cursor_x(10'd500),
        .hold(1'b1), .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    always #5 clk = ~clk;

    // 模拟 BRAM 同步读：地址 → 下一拍数据（walking-1）
    always @(posedge clk)
        rd_data <= 8'h80 >> rd_addr[2:0];

    // 记录 CH0 第 20 行出现竖线的列（只记第一帧）
    integer n = 0;
    integer first = 1;
    integer cols[0:63];
    integer i;
    reg [9:0] last_x = 10'h3FF;

    always @(posedge clk) begin
        if (disp_en && pix_y == 10'd20 && rgb == 12'h0F0 && pix_x > 10'd10) begin
            if (pix_x != last_x) begin
                if (n < 64) begin
                    cols[n] = pix_x;
                    n = n + 1;
                end
                last_x = pix_x;
            end
        end
    end

    initial begin
        #100 rst_n = 1;
        #17000000;   // 约一帧

        $display("CH0 竖线列数 = %0d", n);
        for (i = 0; i < n && i < 64; i = i + 1)
            $display("  col[%0d] = %0d", i, cols[i]);

        if (n < 3) begin
            $display(">>> FAIL : 竖线太少");
        end else if (cols[0] != 281 || cols[1] != 321 || cols[2] != 601) begin
            $display(">>> FAIL : 期望 281/321/601，实际 %0d/%0d/%0d", cols[0], cols[1], cols[2]);
        end else begin
            $display(">>> PASS : 竖线位置正确（281/321/601），无 361 悬空线");
        end
        $finish;
    end

endmodule
