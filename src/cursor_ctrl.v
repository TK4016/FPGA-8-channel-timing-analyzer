`timescale 1ns / 1ps
//=====================================================================
// cursor_ctrl —— 游标位置控制（左右移动）
//---------------------------------------------------------------------
// 功能：左/右按键脉冲 → 游标列号 cursor_x（0~639），到头就停，不绕回。
// 架构：一个带边界保护的加/减计数器。
//=====================================================================
module cursor_ctrl(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       left,      // 游标左移脉冲（已消抖，高有效 1 拍）
    input  wire       right,     // 游标右移脉冲（已消抖）
    output reg  [9:0] cursor_x   // 游标列号 0~639
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cursor_x <= 10'd100;   // 复位在偏左：不要压在 0/320/639 的触发橙线上
        else if (left && cursor_x != 10'd0)
            cursor_x <= cursor_x - 1'b1;   // 左移，到 0 就停
        else if (right && cursor_x != 10'd639)
            cursor_x <= cursor_x + 1'b1;   // 右移，到 639 就停
    end

endmodule
