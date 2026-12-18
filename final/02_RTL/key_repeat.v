`timescale 1ns / 1ps
//=====================================================================
// key_repeat —— 长按连发（按住不放 → 每隔一段时间自动再发一个脉冲）
//---------------------------------------------------------------------
// 为什么要它：游标是 1 像素一步，按一下动一格适合"精细定位"，
//   但要横穿 640 像素就得按 640 次。长按连发让"按住不放就一直走"，
//   短按仍然是一格，两种需求都满足。
//
// 行为：
//   ① level 变高后先等 DELAY_CNT 拍（默认 400ms），这段时间不动
//      —— 这段时间里 key_debounce 已经发过 1 个脉冲，所以不会重复计数
//   ② 之后每 INTERVAL_CNT 拍发 1 个 1 拍脉冲（默认 4ms → 250 步/秒，
//      约 2.6 秒横穿一屏）
//   ③ level 变低（松手）立刻清零，重新按住要重新等延时
//
// 注意：这个模块只负责"发脉冲"，不改变 cursor_ctrl 的接口。
//=====================================================================
module key_repeat #(
    parameter DELAY_CNT    = 40_000_000,  // 400ms @100MHz
    parameter INTERVAL_CNT = 400_000      //   4ms @100MHz
)(
    input  wire clk,
    input  wire rst_n,
    input  wire level,      // 消抖后的按键电平（1 = 按住）
    output reg  pulse       // 连发脉冲，1 拍
);

    reg [27:0] cnt;         // 够数到 40_000_000（2^26 = 67M）
    reg        after_delay; // 0 = 还在首次延时里，1 = 已进入连发

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt         <= 28'd0;
            after_delay <= 1'b0;
            pulse       <= 1'b0;
        end else begin
            pulse <= 1'b0;                  // 默认不出脉冲

            if (!level) begin               // 松手：清零，等下次按下重新计时
                cnt         <= 28'd0;
                after_delay <= 1'b0;
            end else if (!after_delay) begin
                if (cnt == DELAY_CNT - 1) begin
                    cnt         <= 28'd0;
                    after_delay <= 1'b1;
                    pulse       <= 1'b1;    // 首次连发
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end else begin
                if (cnt == INTERVAL_CNT - 1) begin
                    cnt   <= 28'd0;
                    pulse <= 1'b1;          // 之后按间隔连发
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end
        end
    end

endmodule
