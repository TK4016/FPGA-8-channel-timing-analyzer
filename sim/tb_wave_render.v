`timescale 1ns / 1ps
//=====================================================================
// tb_wave_render —— vga_timing + wave_render 联合验证
//---------------------------------------------------------------------
// 激励：模拟 BRAM 同步读，rd_data 每换一个样点就翻转（50% 方波）。
// 检查：
//   ① 高/低电平横线画出来了（wave_cnt > 0）
//   ② 游标白线、触发橙线画出来了
//   ③ 跳变竖线只有 1 像素宽（不能变成 STEP=40 像素的粗块）
//      判据：同一行里出现"相邻两个都是竖线像素"的次数必须为 0
//=====================================================================
module tb_wave_render();

    reg        clk, rst_n;
    wire       pix_en, disp_en, hsync, vsync;
    wire [9:0] pix_x, pix_y;
    wire [9:0] rd_addr;
    wire [11:0] rgb;
    reg  [7:0] rd_data;

    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(hsync), .vsync(vsync),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    wave_render #(.STEP(40), .NSAMP(16), .ROW_H(60)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(10'd0), .trig_px(10'd0), .cursor_x(10'd100), .hold(1'b1),
        .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    initial clk = 0;
    always #5 clk = ~clk;          // 100MHz

    // 模拟 wave_ram 的同步读：地址变了下拍数据才变；地址奇偶交替 → 方波
    always @(posedge clk)
        rd_data <= rd_addr[0] ? 8'hFF : 8'h00;

    // 与 rgb 对齐的坐标：rgb 比 pix_x/pix_y 晚 2 拍（rd_addr 1 拍 + BRAM 1 拍），
    // 所以这里必须打 2 拍，否则竖线会被"同一像素的相邻两拍"重复计到两个 x 上，
    // 误报"竖线宽了"（把 1px 的竖线算成 2px）。
    reg [9:0] x_d, y_d, x_d2, y_d2;
    reg       de_d, de_d2;
    always @(posedge clk) begin
        x_d <= pix_x;   y_d  <= pix_y;   de_d  <= disp_en;
        x_d2 <= x_d;    y_d2 <= y_d;     de_d2 <= de_d;
    end

    integer wave_cnt   = 0;    // 横向电平线像素
    integer cursor_cnt = 0;    // 白色游标像素
    integer trig_cnt   = 0;    // 橙色触发像素
    integer edge_cnt   = 0;    // 跳变竖线像素（只在通道内部行 13~41 出现）
    integer wide_edge  = 0;    // 竖线横向连成 2 像素的次数（应该是 0）

    wire [5:0] row_d = y_d2 % 60;                     // 通道内行号（tb 里可以取模）
    wire       mid   = (row_d > 12) && (row_d < 42); // 只有竖线会画在这些行

    reg  prev_edge = 1'b0;
    reg  [9:0] prev_x = 10'd0;

    always @(posedge clk) begin
        if (de_d2) begin
            if      (rgb == 12'hFFF) cursor_cnt = cursor_cnt + 1;
            else if (rgb == 12'hF80) trig_cnt   = trig_cnt + 1;
            else if (rgb != 12'h000) wave_cnt   = wave_cnt + 1;
        end

        if (de_d2 && mid && rgb != 12'h000 && rgb != 12'hFFF && rgb != 12'hF80) begin
            edge_cnt = edge_cnt + 1;
            if (prev_edge && (x_d2 == prev_x + 10'd1))
                wide_edge = wide_edge + 1;   // 上一个像素也是竖线 → 竖线变粗了
            prev_edge <= 1'b1;
        end else begin
            prev_edge <= 1'b0;
        end
        prev_x <= x_d2;
    end

    integer errors = 0;
    integer bad_line = 0;      // 行首 sidx 没有归零的次数（应该为 0）

    // 行首检查：每个可见行的第 1 列，样点序号必须是 0。
    // 如果 sub/sidx 一路数过行消隐，下一行会从别的样点开始，画面按行错位。
    always @(posedge clk) begin
        if (disp_en && pix_x == 10'd1 && u_wave.sidx !== 4'd0)
            bad_line = bad_line + 1;
    end

    initial begin
        rst_n = 0;
        #100 rst_n = 1;
        #17000000;   // 约 1 帧（每帧 800*525/25MHz ≈ 16.8ms）

        $display("wave_cnt=%0d  cursor_cnt=%0d  trig_cnt=%0d  edge_cnt=%0d  wide_edge=%0d  bad_line=%0d",
                 wave_cnt, cursor_cnt, trig_cnt, edge_cnt, wide_edge, bad_line);

        if (bad_line != 0)   begin errors=errors+1; $display("FAIL: 行首 sidx 没有归零（画面会按行错位）"); end
        else                       $display("  ok : 每个可见行的样点序号都从 0 开始");

        if (wave_cnt == 0)   begin errors=errors+1; $display("FAIL: 没有画出波形横线"); end
        else                       $display("  ok : 8 路电平横线有像素");
        if (cursor_cnt == 0) begin errors=errors+1; $display("FAIL: 没有游标白线"); end
        else                       $display("  ok : 游标白线有像素");
        if (trig_cnt == 0)   begin errors=errors+1; $display("FAIL: 没有触发橙线"); end
        else                       $display("  ok : 触发橙线有像素");
        if (edge_cnt == 0)   begin errors=errors+1; $display("FAIL: 没有跳变竖线"); end
        else                       $display("  ok : 跳变竖线有像素");
        if (wide_edge != 0)  begin errors=errors+1; $display("FAIL: 跳变竖线不是 1 像素宽（宽了 %0d 次）", wide_edge); end
        else                       $display("  ok : 跳变竖线都是 1 像素宽");

        if (errors == 0)
            $display(">>> PASS : 0 errors");
        else
            $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
