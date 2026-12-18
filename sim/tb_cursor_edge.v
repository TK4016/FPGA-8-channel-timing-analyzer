`timescale 1ns / 1ps
//=====================================================================
// tb_cursor_edge -- temporary diagnostic: cursor / trigger line at x=639
//---------------------------------------------------------------------
// wave_render delays pixel attributes by 2 clocks to match the BRAM
// read latency, but hsync/vsync/pix_x are not delayed.  Check whether a
// white cursor line / orange trigger line at column 639 still lands in
// the active region (pix_x < 640) or is pushed into horizontal blanking.
// rd_data is constant 0 -> only low level lines, no vertical edges.
//=====================================================================
module tb_cursor_edge();

    reg clk = 0, rst_n = 0;

    wire pix_en, disp_en, hsync, vsync;
    wire [9:0] pix_x, pix_y, rd_addr;
    wire [11:0] rgb;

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
        .start_addr(10'd0), .trig_px(10'd639), .cursor_x(10'd100), .hold(1'b1),
        .rd_data(8'h00), .rd_addr(rd_addr), .rgb(rgb)
    );

    always #5 clk = ~clk;

    integer white_vis  = 0;   // white pixel with pix_x < 640
    integer white_hid  = 0;   // white pixel in blanking
    integer orange_vis = 0;
    integer orange_hid = 0;
    integer w_first = -1, w_last = -1;

    always @(posedge clk) begin
        if (rgb == 12'hFFF) begin
            if (pix_x < 10'd640 && pix_y < 10'd480) begin
                white_vis = white_vis + 1;
                if (w_first < 0) w_first = pix_x;
                w_last = pix_x;
            end else
                white_hid = white_hid + 1;
        end
        if (rgb == 12'hF80) begin
            if (pix_x < 10'd640 && pix_y < 10'd480) orange_vis = orange_vis + 1;
            else                                     orange_hid = orange_hid + 1;
        end
    end

    initial begin
        #100 rst_n = 1;
        #17000000;
        $display("cursor_x=100 : white_vis=%0d white_hid=%0d first_x=%0d last_x=%0d",
                 white_vis, white_hid, w_first, w_last);
        $display("trig_px =639 : orange_vis=%0d orange_hid=%0d",
                 orange_vis, orange_hid);
        if (orange_vis == 0)
            $display(">>> orange 639 NOT visible in active region");
        else
            $display(">>> orange 639 visible");
        $finish;
    end

endmodule
