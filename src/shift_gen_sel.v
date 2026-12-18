`timescale 1ns / 1ps
//=====================================================================
// shift_gen_sel —— 三档移位时钟 + 内置 walking-1 源
//---------------------------------------------------------------------
// 为什么用三个 shift_gen 实例：
//   shift_gen 的 DIV 是"综合期参数"，没法在运行时改。为了完全不动
//   src\shift_gen.v，这里同时例化 100k/50k/20k 三个实例，再用 sel 选
//   它们的 shift_en / sig_out。
//
// 注意：三个实例一直在跑，切换时被选中的 sig_out 相位可能跳一下；
//       顶层会让切换脉冲同时 restart 采集，所以不会把新旧数据混一屏。
//=====================================================================
module shift_gen_sel #(
    parameter DIV_100K = 1000,   // 100MHz / 1000 = 100kHz
    parameter DIV_50K  = 2000,   // 100MHz / 2000 =  50kHz
    parameter DIV_20K  = 5000    // 100MHz / 5000 =  20kHz
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [1:0] sel,       // 0=100k 1=50k 2=20k
    output wire       shift_en,  // 选中的采样节拍
    output wire [7:0] sig_out    // 选中的 walking-1 信号
);

    wire       en100, en50, en20;
    wire [7:0] s100,  s50,  s20;

    shift_gen #(.DIV(DIV_100K)) u_100 (
        .clk(clk), .rst_n(rst_n), .shift_en(en100), .sig_out(s100)
    );
    shift_gen #(.DIV(DIV_50K)) u_50 (
        .clk(clk), .rst_n(rst_n), .shift_en(en50), .sig_out(s50)
    );
    shift_gen #(.DIV(DIV_20K)) u_20 (
        .clk(clk), .rst_n(rst_n), .shift_en(en20), .sig_out(s20)
    );

    assign shift_en = (sel == 2'd0) ? en100 :
                      (sel == 2'd1) ? en50  : en20;

    assign sig_out  = (sel == 2'd0) ? s100 :
                      (sel == 2'd1) ? s50  : s20;

endmodule
