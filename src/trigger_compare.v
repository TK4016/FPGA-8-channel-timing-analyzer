`timescale 1ns / 1ps
//=====================================================================
// trigger_compare —— 触发字比较器
//---------------------------------------------------------------------
// 功能：拿当前 8 路信号 signal_in 和触发字 trigger_word（8 个拨码开关）比较，
//       完全相等时，出一个 1 拍高脉冲 trig_pulse（不是一直高电平）。
// 架构：组合比较 + 上升沿检测。
//=====================================================================
module trigger_compare (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] signal_in,     // 当前 8 路信号（shift_gen 的 sig_out）
    input  wire [7:0] trigger_word,  // 触发字 TW（8 个拨码开关）
    output reg        trig_pulse     // 匹配的那一瞬间，出一个 1 拍脉冲
);

    // 组合比较：完全相等为 1。注意是"=="，逐位比 8 位。
    wire match = (signal_in == trigger_word);

    // 上一拍的 match，用来找"从不等变相等"的上升沿
    reg match_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            match_d    <= 1'b0;
            trig_pulse <= 1'b0;
        end else begin
            match_d    <= match;               // 记下这一拍的比较结果
            trig_pulse <= match && !match_d;   // 这一拍相等、上一拍不相等 → 上升沿 → 单脉冲
        end
    end

endmodule
