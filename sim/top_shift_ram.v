`timescale 1ns / 1ps
module top_shift_ram #(
    parameter DIV = 1000
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] trigger_word,
    input  wire [9:0] cursor_x,          // ← 10 位（0~639）
    input  wire       mode_pulse,        // 消抖后的模式切换脉冲
    input  wire       restart,           // 触发字变了：重新开始采集
    input  wire [9:0] rd_addr_render,    // ← 新增：VGA 渲染读地址
    output wire [9:0] start_addr,
    output wire [9:0] trig_px,           // ← 10 位（0~639）
    output wire [7:0] cur_data,
    output wire [7:0] rd_data_render,    // ← 新增：VGA 渲染读数据
    output wire       hold,
    output wire [7:0] sig_out,
    output wire [9:0] wr_addr,
    output wire       capturing,
    output wire       captured
);

    wire shift_en, trig_pulse, wr_en;

    // 游标读地址（窗口起点 + 游标列，环形绕回）
    wire [10:0] cursor_sum = start_addr + cursor_x;
    wire [9:0]  cursor_rd_addr = (cursor_sum >= 640) ? (cursor_sum - 640) : cursor_sum;

    // 触发模式：0=左 1=中 2=右
    // 【同步复位】trig_mode 经 offset → start_addr → 游标读地址，最后驱动 BRAM 的
    //   地址脚；异步复位会让 Vivado 报 REQP-1840。改同步后地址只在时钟沿变。
    reg [1:0] trig_mode;
    always @(posedge clk) begin
        if (!rst_n)
            trig_mode <= 2'd0;
        else if (mode_pulse)
            trig_mode <= (trig_mode == 2'd2) ? 2'd0 : trig_mode + 1'b1;
    end

    // 读窗口起点 = 触发点 - 偏移量（环形）
    // 【注意单位】offset 是"样点"，不是像素！
    //   一屏只显示 NSAMP=16 个样点（STEP=40），所以触发点要落在窗口的
    //   第 0 / 8 / 15 个样点，对应屏幕列 0 / 320 / 600。
    //   原来写 320/639 是假设"640 个样点全部画在 640 列上"，和 STEP=40 矛盾：
    //   中/右模式下窗口会跑到触发点之前 320/639 个样点，屏幕上根本看不到触发点。
    wire [9:0] offset = (trig_mode == 2'd0) ? 10'd0 :
                        (trig_mode == 2'd1) ? 10'd8 : 10'd15;
    wire [10:0] start_sum = {1'b0, wr_addr} + (11'd640 - {1'b0, offset});
    assign start_addr = (start_sum >= 640) ? (start_sum - 640) : start_sum;

    // 触发列（像素）：0 / 320 / 639。右模式 639 落在第 15 个样点的最后一列，
    // 仍然属于触发样点，视觉上在屏幕最右端。
    assign trig_px = (trig_mode == 2'd0) ? 10'd0 :
                     (trig_mode == 2'd1) ? 10'd320 : 10'd639;
    assign hold    = captured;

    shift_gen #(.DIV(DIV)) u_shift (
        .clk(clk), .rst_n(rst_n), .shift_en(shift_en), .sig_out(sig_out)
    );

    trigger_compare u_trig (
        .clk(clk), .rst_n(rst_n),
        .signal_in(sig_out), .trigger_word(trigger_word),
        .trig_pulse(trig_pulse)
    );

    capture_ctrl #(.DEPTH(640)) u_ctrl (
        .clk(clk), .rst_n(rst_n),
        .sample_en(shift_en), .trig_pulse(trig_pulse),
        .restart(restart),
        .wr_en(wr_en), .capturing(capturing), .captured(captured)
    );

    wave_ram #(.DEPTH(640)) u_ram (
        .clk  (clk),
        .rst_n(rst_n),
        .wr_en(wr_en), .wr_data(sig_out), .wr_addr(wr_addr),
        .rd_addr (rd_addr_render), .rd_data (rd_data_render),   // ← 接 VGA
        .rd_addr2(cursor_rd_addr), .rd_data2(cur_data)           // 游标 → LED
    );

endmodule