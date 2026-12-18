`timescale 1ns / 1ps
//=====================================================================
// vga_timing —— VGA 640x480@60 时序（单 100MHz 时钟域 + 像素使能）
//---------------------------------------------------------------------
// 功能：产生 VGA 的行/场同步、像素坐标、可视区标志，以及像素使能 pix_en。
// 关键改动：不再用 25MHz 派生时钟，而是全部跑 100MHz，
//           每 4 个 100M 拍出一个 pix_en（25MHz 节拍），计数器按 pix_en 走。
// 为什么：一个工程只用一个时钟源；分频只能当"使能"，不能当时钟。
//=====================================================================
module vga_timing (
    input  wire       clk_100m,   // 100MHz 系统时钟
    input  wire       rst_n,
    output wire       hsync,      // 行同步，低有效
    output wire       vsync,      // 场同步，低有效
    output wire [9:0] pix_x,      // 0~799（可视 0~639）
    output wire [9:0] pix_y,      // 0~524（可视 0~479）
    output wire       disp_en,    // 1 = 在 640x480 可视区
    output wire       pix_en      // 像素使能：每 4 个 100M 拍一个
);

    reg [1:0] div_cnt;   // 4 分频：0,1,2,3 循环
    reg [9:0] hcnt;      // 行计数 0~799
    reg [9:0] vcnt;      // 场计数 0~524

    // ---- 4 分频，生成像素节拍 ----
    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) div_cnt <= 2'd0;
        else        div_cnt <= div_cnt + 1'b1;
    end
    assign pix_en = (div_cnt == 2'd3);   // 每个 4 拍周期的最后一拍

    // ---- 行计数：每个像素节拍走一格，0~799 循环 ----
    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) hcnt <= 10'd0;
        else if (pix_en) hcnt <= (hcnt == 10'd799) ? 10'd0 : hcnt + 1'b1;
    end

    // ---- 场计数：每行结束走一格，0~524 循环 ----
    always @(posedge clk_100m or negedge rst_n) begin
        if (!rst_n) vcnt <= 10'd0;
        else if (pix_en && hcnt == 10'd799)
            vcnt <= (vcnt == 10'd524) ? 10'd0 : vcnt + 1'b1;
    end

    // ---- 输出（组合） ----
    assign pix_x   = hcnt;
    assign pix_y   = vcnt;
    assign disp_en = (hcnt < 10'd640) && (vcnt < 10'd480);
    assign hsync   = (hcnt >= 10'd656 && hcnt <= 10'd751) ? 1'b0 : 1'b1;
    assign vsync   = (vcnt >= 10'd490 && vcnt <= 10'd491) ? 1'b0 : 1'b1;

endmodule
