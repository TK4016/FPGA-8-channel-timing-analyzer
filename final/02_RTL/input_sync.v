`timescale 1ns / 1ps
//=====================================================================
// input_sync —— 外部异步输入的两级同步
//---------------------------------------------------------------------
// 用途：把 J5 进来的 8 路外部信号先打两拍，再送进 100MHz 逻辑，
//       避免亚稳态。注意：两级同步只保证"每一位"稳定，不保证
//       8 位同时变化（总线偏斜）。本设计在 100kHz 采样节拍上取数，
//       对外部慢信号足够；如果要严格同拍，再加一级 shift_en 锁存。
//=====================================================================
module input_sync #(
    parameter W = 8
)(
    input  wire         clk,
    input  wire         rst_n,
    input  wire [W-1:0] async_in,
    output reg  [W-1:0] sync_out
);

    reg [W-1:0] s1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1       <= {W{1'b0}};
            sync_out <= {W{1'b0}};
        end else begin
            s1       <= async_in;
            sync_out <= s1;
        end
    end

endmodule
