`timescale 1ns / 1ps
//=====================================================================
// key_debounce —— 按键消抖（按一下只出一个脉冲）
//---------------------------------------------------------------------
// 功能：机械按键按下时会"抖"（一按下去电平跳很多次），直接接会误判成
//       按了好几下。本模块等电平稳定 10ms 才认，并在"松开→按下"的
//       稳定瞬间出一个 1 拍高脉冲 key_out。
//
// 【极性说明 · 重要】
//   EGO1 板右侧 5 个通用按键（S0~S4）默认低电平、按下为高电平，
//   所以 PRESS_LEVEL 默认 = 1'b1（高有效）。见 EGo1 用户手册 "5.1 按键"。
//   如果哪天换板子/换按键是低有效，只改 PRESS_LEVEL = 1'b0 即可，
//   不要再去改判断逻辑。
//   注意：专用复位键 S6(P15) 是低有效，它接的是 rst_n，不经过本模块。
//
// 架构：① 两级同步（异步按键进同步域）
//       ② 稳定计数（CNT_MAX 拍电平不变才认）
//       ③ 确认电平从"松开"翻到"按下"的那一拍出脉冲
//=====================================================================
module key_debounce #(
    parameter CNT_MAX     = 999_999,   // 消抖时间：10ms @100MHz = 1_000_000 拍
    parameter PRESS_LEVEL = 1'b1       // 按下时的电平（EGO1 通用按键 = 1）
)(
    input  wire clk,
    input  wire rst_n,
    input  wire key_in,    // 物理按键（EGO1：按下 = 1）
    output reg  key_out,   // 按下（消抖后）→ 1 拍高脉冲
    output wire key_level  // 消抖后的电平：1 = 一直按着（给"长按连发"用）
);

    //------------------------------------------------------------------
    // ① 两级同步：按键是异步输入，先打两拍，消亚稳态
    //------------------------------------------------------------------
    reg key_s1, key_s2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_s1 <= 1'b0;
            key_s2 <= 1'b0;
        end else begin
            key_s1 <= key_in;
            key_s2 <= key_s1;
        end
    end

    //------------------------------------------------------------------
    // ② 稳定计数 + ③ 按下边沿出脉冲
    //    level_d  = 已经"确认"的按键电平
    //    key_s2 与 level_d 不同 → 可能刚变化，计数等它稳定；
    //    稳定满 CNT_MAX 拍才更新 level_d，若新电平正好是"按下"就出脉冲。
    //------------------------------------------------------------------
    reg [19:0] cnt;        // 20 位，够数到 1_000_000
    reg        level_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt     <= 20'd0;
            level_d <= ~PRESS_LEVEL;   // 复位时当作"松开"
            key_out <= 1'b0;
        end else begin
            key_out <= 1'b0;           // 默认不出脉冲（保证只高 1 拍）

            if (key_s2 == level_d) begin
                cnt <= 20'd0;          // 没变化（或抖动又变回去了）→ 重新计
            end else if (cnt == CNT_MAX - 1) begin
                cnt     <= 20'd0;      // 稳定够久，认这个新电平
                level_d <= key_s2;
                if (key_s2 == PRESS_LEVEL)
                    key_out <= 1'b1;   // 只认"按下"，松开不出脉冲
            end else begin
                cnt <= cnt + 1'b1;     // 还在等它稳定
            end
        end
    end

    // 把"已确认的电平"引出来给 key_repeat 做长按连发
    assign key_level = level_d;

endmodule
