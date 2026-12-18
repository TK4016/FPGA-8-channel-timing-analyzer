`timescale 1ns / 1ps
//=====================================================================
// tb_render_dump —— 把 wave_render 一帧的输出 dump 成 CSV，离线转 PNG
//---------------------------------------------------------------------
// 目的：验证"波形长什么样"（有没有多出的底边、竖线是否 1px）。
// 数据源模拟冒烟版：rd_data = walking-1，地址每变一个样点换一路。
// 输出格式：enable,x,y,rgb（每个像素一行，enable=1 表示可视区）
//=====================================================================
module tb_render_dump();

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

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
        .start_addr(10'd0),
        .trig_px(10'd999),      // 不画触发线
        .cursor_x(10'd1023),    // 不画游标
        .hold(1'b1),
        .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    // 模拟 BRAM 同步读：地址变的下拍数据才变
    always @(posedge clk)
        rd_data <= 8'h01 << (rd_addr[2:0]);   // walking-1，静止

    integer fd;
    integer fd2;

    initial begin
        fd = $fopen("render_dump.csv", "w");
        fd2 = $fopen("trace.csv", "w");
        #100 rst_n = 1'b1;
        // 一帧 800*525 像素、每像素 4 个 100M 拍 ≈ 1.68M 拍；dump 1.3 帧足够
        repeat (2_200_000) @(posedge clk);
        $fclose(fd);
        $fclose(fd2);
        $display("dump done");
        $finish;
    end

    // 坐标按"两个像素"延迟对齐 rgb（rgb 比当前像素晚 2 拍）
    reg [9:0] px1 = 10'd0, px2 = 10'd0, py1 = 10'd0, py2 = 10'd0;
    always @(posedge clk) begin
        if (pix_en) begin
            px1 <= pix_x;  py1 <= pix_y;
            px2 <= px1;    py2 <= py1;
        end
    end

    integer warm = 0;
    always @(posedge clk) begin
        if (!rst_n) warm <= 0;
        else if (pix_en) begin
            if (warm > 2) $fdisplay(fd, "%0d,%0d,%0d,%0d", u_wave.de_d2, px2, py2, u_wave.rgb);
            if (warm > 2 && warm < 210)
                $fdisplay(fd2, "%0d,%0d,%0d,%0d,%0d,%0d,%0d", px2, py2, u_wave.sub_d2, u_wave.lvl, u_wave.lvl_d, rd_addr, rd_data);
            warm <= warm + 1;
        end
    end

endmodule
