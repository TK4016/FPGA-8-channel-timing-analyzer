`timescale 1ns / 1ps
//=====================================================================
// src_select —— 数据源选择（内置 walking-1 / 外部 J5 8 路）
//---------------------------------------------------------------------
// 把原来散在 top 里的四件事收在一起：
//   1) 外部 8 路两级同步（input_sync）
//   2) 拨码两级同步 + 触发字有效性（trigger_word，STRICT 参数或 strict_dip 运行时模式）
//   3) S1 按键翻转 use_ext（key_debounce）
//   4) din / trigger_word 的二选一 mux
//
// 重要：use_ext 只在配置时用 initial 赋初值，**S6 复位不会把它改回去**。
//   这样“按 S1 切外部 → 按 S6 重新采集”不会又跳回内置源。
//   上电默认值由 USE_EXT_DEFAULT 决定（默认 0 = 内置）。
//=====================================================================
module src_select #(
    parameter STRICT           = 1'b0,     // 0=非 one-hot 回落 0x80；1=严格
    parameter ZERO_TO_80       = 1'b1,     // STRICT=1 时，拨码全 0 是否回落 0x80
    parameter RESTART_CNT      = 999_999,  // 拨码稳定多少拍算换触发字
    parameter KEY_DEBOUNCE_CNT = 999_999,  // S1 消抖
    parameter KEY_PRESS_LEVEL  = 1'b1,     // EGO1 通用键按下=1
    parameter USE_EXT_DEFAULT  = 1'b0      // 上电默认：0=内置，1=外部
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,          // 8 个拨码 = 触发字
    input  wire       strict_dip,  // 运行时模式：0=宽松，1=严格
    input  wire       key_src,     // S1：源切换
    input  wire [7:0] ext_in,      // J5 外部 8 路（异步）
    input  wire [7:0] sig_out,     // 内置 walking-1
    output wire [7:0] din,         // 真正送进采集的 8 位
    output wire [7:0] trigger_word,// 当前使用的触发字
    output wire       use_ext,     // 1=外部
    output wire       src_pulse,   // S1 按下单拍脉冲（顶层用它 restart）
    output wire       tw_restart   // 拨码稳定变化单拍脉冲（顶层用它 restart）
);

    wire [7:0] ext_sync;
    wire [7:0] sw_sync;
    wire [7:0] tw_internal;

    // ---- 外部 8 路同步 ----
    input_sync #(.W(8)) u_ext_sync (
        .clk(clk), .rst_n(rst_n),
        .async_in(ext_in), .sync_out(ext_sync)
    );

    // ---- 拨码 -> 触发字（含 strict 口径、restart 检测）----
    trigger_word #(
        .REVERSE    (1'b0),
        .STRICT     (STRICT),
        .ZERO_TO_80 (ZERO_TO_80),
        .RESTART_CNT(RESTART_CNT)
    ) u_tw (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(strict_dip),
        .tw(tw_internal), .sw_sync(sw_sync),
        .one_hot(), .restart(tw_restart)
    );

    // ---- S1 消抖 ----
    key_debounce #(
        .CNT_MAX    (KEY_DEBOUNCE_CNT),
        .PRESS_LEVEL(KEY_PRESS_LEVEL)
    ) u_src (
        .clk(clk), .rst_n(rst_n),
        .key_in(key_src), .key_out(src_pulse), .key_level()
    );

    // ---- 源选择：只在 S1 按下时翻转；S6 复位不改 ----
    reg use_ext_r;
    initial use_ext_r = USE_EXT_DEFAULT;

    always @(posedge clk) begin
        if (src_pulse)
            use_ext_r <= ~use_ext_r;
    end

    assign use_ext      = use_ext_r;
    assign din          = use_ext_r ? ext_sync   : sig_out;
    assign trigger_word = use_ext_r ? sw_sync    : tw_internal;

endmodule
