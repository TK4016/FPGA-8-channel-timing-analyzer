`timescale 1ns / 1ps
//=====================================================================
// shift_gen —— 内置 8 位循环移位信号源（走马灯自测源）
//---------------------------------------------------------------------
// 功能：把 100MHz 系统时钟分频，得到 100kHz 的"移位节拍" shift_en；
//       每来一个节拍，sig_out 循环右移一位，产生 8 路依次错开的方波。
//       序列：0x80 -> 0x40 -> 0x20 -> 0x10 -> 0x08 -> 0x04 -> 0x02 -> 0x01 -> 0x80
// 架构：一个分频计数器 + 一个移位寄存器，合在同一个 always 块里。
//=====================================================================
module shift_gen #(
    parameter DIV = 1000        // 分频比：100MHz / DIV = 移位频率
)(
    input  wire       clk,       // 100MHz 系统时钟
    input  wire       rst_n,     // 复位，低有效（0 = 复位）
    output reg        shift_en,  // 移位节拍：每 DIV 个时钟，出一个 1 拍高电平
    output reg  [7:0] sig_out    // 8 路自测信号（8 位 = 8 路，1 位高电平走马灯）
);

    // ---- 分频计数器：0,1,2,...,DIV-1 一直循环 ----
    // 为什么 14 位：DIV=1000 只要 10 位，但留宽到 14 位，
    // 将来做 20kHz(DIV=5000) / 50kHz(DIV=2000) 档位也不用改宽度。
    reg [13:0] div_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin                       // 复位：所有寄存器回到初值
            div_cnt  <= 14'd0;
            shift_en <= 1'b0;
            sig_out  <= 8'h80;                  // 初值：最高位为 1
        end else begin
            // 默认这一拍不出节拍；只有计数到顶的那一拍才出
            shift_en <= 1'b0;

            if (div_cnt == DIV - 1) begin       // 数满 DIV 拍（比如 1000 拍）
                div_cnt  <= 14'd0;              // 计数器回 0
                shift_en <= 1'b1;               // 出一个节拍
                // 循环右移一位：把最低位移到最高位，其余各位依次右移
                sig_out  <= {sig_out[0], sig_out[7:1]};
            end else begin
                div_cnt <= div_cnt + 1'b1;      // 没到顶：继续数
            end
        end
    end

endmodule
