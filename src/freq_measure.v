`timescale 1ns / 1ps
//=====================================================================
// freq_measure —— 外部 CH0 频率测量（闸门计数 + 双 dabble BCD）
//---------------------------------------------------------------------
// 在 CLK_HZ 时钟下，用 GATE_MS 毫秒闸门统计 sig_in 上升沿个数：
//     freq_hz = edges * (1000 / GATE_MS)
// 默认 GATE_MS=100：100ms 闸门，分辨率 10Hz，每 100ms 刷新一次。
//
// 为什么不用采样点测频：
//   100kHz 采样下 CH0≈22.5kHz，一个周期只有 4~5 个样点，单周期分辨率很粗；
//   直接用 100MHz 时钟做闸门计数，100ms 可数到数千个沿，精度约 0.04%。
//
// 输出：
//   hz  : 频率（Hz，二进制，≤99999）
//   bcd : 频率的 5 位 BCD（供 VGA 文字显示，高位在前）
//=====================================================================
module freq_measure #(
    parameter CLK_HZ  = 100_000_000,
    parameter GATE_MS = 100
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        sig_in,
    input  wire        restart,   // 通道切换时清计数（同步单拍）
    output reg  [16:0] hz,
    output reg  [19:0] bcd
);

    localparam GATE_CYCLES = (CLK_HZ / 1000) * GATE_MS;
    localparam FACTOR      = 1000 / GATE_MS;

    // ---- 1) 两级同步 + 上升沿 ----
    reg s1, s2, s2d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin s1 <= 1'b0; s2 <= 1'b0; s2d <= 1'b0; end
        else        begin s1 <= sig_in; s2 <= s1; s2d <= s2; end
    end
    wire rise = s2 & ~s2d;

    // ---- 2) 闸门 / 边沿计数 ----
    reg [23:0] gate_cnt;
    reg [13:0] edge_cnt;
    reg [13:0] raw;
    reg        start_conv;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gate_cnt   <= 24'd0;
            edge_cnt   <= 14'd0;
            raw        <= 14'd0;
            start_conv <= 1'b0;
        end else if (restart) begin
            gate_cnt   <= 24'd0;
            edge_cnt   <= 14'd0;
            raw        <= 14'd0;
            start_conv <= 1'b0;
        end else begin
            start_conv <= 1'b0;
            if (gate_cnt == GATE_CYCLES - 1) begin
                gate_cnt   <= 24'd0;
                raw        <= edge_cnt;
                edge_cnt   <= 14'd0;
                start_conv <= 1'b1;
            end else begin
                gate_cnt <= gate_cnt + 1'b1;
                if (rise) edge_cnt <= edge_cnt + 1'b1;
            end
        end
    end

    // ---- 3) 频率换算（常数乘，综合成移位相加，不用 DSP）----
    wire [23:0] hz_mul   = raw * FACTOR;
    wire [16:0] hz_clamp = (hz_mul > 24'd99999) ? 17'd99999 : hz_mul[16:0];

    // ---- 4) 双 dabble：17 位二进制 -> 5 位 BCD（顺序 17 拍）----
    function [3:0] add3(input [3:0] d);
        add3 = (d >= 4'd5) ? (d + 4'd3) : d;
    endfunction

    reg        conv_busy;
    reg [4:0]  conv_cnt;
    reg [16:0] bin_sh;
    reg [19:0] bcd_acc;
    reg [16:0] hz_latch;

    wire [19:0] bcd_corr = { add3(bcd_acc[19:16]), add3(bcd_acc[15:12]),
                             add3(bcd_acc[11:8]),  add3(bcd_acc[7:4]),
                             add3(bcd_acc[3:0]) };
    wire [19:0] bcd_shift = (bcd_corr << 1) | {19'd0, bin_sh[16]};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            conv_busy <= 1'b0; conv_cnt <= 5'd0;
            bin_sh <= 17'd0; bcd_acc <= 20'd0; hz_latch <= 17'd0;
            hz <= 17'd0; bcd <= 20'd0;
        end else if (restart) begin
            conv_busy <= 1'b0; conv_cnt <= 5'd0;
            bin_sh <= 17'd0; bcd_acc <= 20'd0; hz_latch <= 17'd0;
            hz <= 17'd0; bcd <= 20'd0;
        end else if (start_conv) begin
            conv_busy <= 1'b1;
            conv_cnt  <= 5'd0;
            bin_sh    <= hz_clamp;
            bcd_acc   <= 20'd0;
            hz_latch  <= hz_clamp;
        end else if (conv_busy) begin
            bcd_acc <= bcd_shift;
            bin_sh  <= {bin_sh[15:0], 1'b0};
            if (conv_cnt == 5'd16) begin
                conv_busy <= 1'b0;
                bcd <= bcd_shift;
                hz  <= hz_latch;
            end else begin
                conv_cnt <= conv_cnt + 1'b1;
            end
        end
    end

endmodule
