`timescale 1ns / 1ps
//=====================================================================
// clk_gear —— 采样时钟档位选择
//---------------------------------------------------------------------
// 用途：按键每按一次，sel 循环 0 -> 1 -> 2 -> 0
//       0 = 100 kHz，1 = 50 kHz，2 = 20 kHz
// 说明：本模块只输出"档位"和显示用 fs_khz，不产生任何时钟；
//       真正的分频在 shift_gen_sel 里用三个 shift_gen 实现。
//=====================================================================
module clk_gear #(
    parameter [1:0] DEFAULT_SEL = 2'd0
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        pulse,      // 按键消抖后的单拍脉冲
    output reg  [1:0]  sel,        // 0=100k 1=50k 2=20k
    output wire [15:0] fs_khz      // 给 VGA 文字用
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sel <= DEFAULT_SEL;
        else if (pulse) begin
            case (sel)
                2'd0:    sel <= 2'd1;   // 100k -> 50k
                2'd1:    sel <= 2'd2;   // 50k  -> 20k
                default: sel <= 2'd0;   // 20k  -> 100k
            endcase
        end
    end

    assign fs_khz = (sel == 2'd0) ? 16'd100 :
                    (sel == 2'd1) ? 16'd50  : 16'd20;

endmodule
