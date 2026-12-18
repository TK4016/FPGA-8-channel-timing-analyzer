`timescale 1ns / 1ps
//=====================================================================
// top_smoke —— 最小整合"冒烟"版本：只让 VGA 显示"在动的 8 路波形"
//---------------------------------------------------------------------
// 目的（2026-11-20：全功能上板异常后的降级排查）：
//   把"显示通路"(vga_timing + wave_render)单独跑起来，不接采集/触发/
//   BRAM/游标/LED，用来把"显示 bug"和"采集 bug"拆开判断。
//
// 数据源：rd_data 不用真 BRAM，而是用 rd_addr[2:0] + 慢速滚动相位生成
//   walking-1（每 ~84ms 相位 +1），模拟"一块一直变的 RAM"，肉眼可见滚动。
//
// 端口：与 src\EGO1.xdc 完全对齐（全部声明，避免约束找不到端口）。
// 注意：本文件不进主线 build.tcl，是独立的最小工程（见 smoke\build_smoke.tcl）。
//=====================================================================
module top_smoke #(
    parameter STEP   = 40,
    parameter SCROLL = 1'b1        // 0 = 画面静止（推荐，和真实"触发捕获后冻结"一致）
                                   // 1 = 数据慢慢左移，模拟实时采集
)(
    input  wire       clk,          // 100MHz
    input  wire       rst_n,        // S6(P15) 低有效
    input  wire [7:0] sw,           // 拨码（这里只拿来做 LED 自检）
    input  wire       key_mode,
    input  wire       key_left,
    input  wire       key_right,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [7:0] led,
    output wire       led_capturing,
    output wire       led_captured,
    output wire       led_hold
);

    // ---- 1) VGA 时序：同步/坐标/像素使能 ----
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    // ---- 2) 滚动相位 ----
    // SCROLL=0：phase 恒 0，画面完全静止 —— 和真实设计"触发捕获后冻结"一致，
    //           也是看波形形状该有的状态（参考图就是静止的）。
    // SCROLL=1：每 2^23 拍 ≈ 84ms 让走马灯挪一格（= 40px/84ms，约 1.3s 横穿一屏）。
    //           方向是"左移"，这是实时采集视图的正确行为：新数据从右边进、旧数据往左走。
    //           想更慢：把 [25:23] 再往左挪两位（[27:25] ≈ 336ms 一格）。
    //           想反向（右移）：把下面 (rd_addr[2:0] + phase) 改成 (rd_addr[2:0] - phase)。
    //           之前的 [23:21] 是 21ms 一格，太快（40px/21ms），和注释不符，已改。
    reg [27:0] ph_cnt;                  // 28 位：够取到 [27:25]（≈336ms 一格）
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) ph_cnt <= 28'd0;
        else        ph_cnt <= ph_cnt + 1'b1;
    end

    // 【关键】相位只在"帧首"更新（pix_x==0 && pix_y==0，每 16.7ms 一次）。
    // 否则 21/84ms 一次的相位跳变会落在帧中间：一帧里左半屏旧相位、右半屏新相位，
    // 出现一条竖着的"撕裂缝"，看起来像在抖 —— 这就是之前"一直在抖"的第二个原因。
    wire [2:0] phase_now = SCROLL ? ph_cnt[25:23] : 3'd0;
    reg  [2:0] phase;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) phase <= 3'd0;
        else if (pix_en && pix_x == 10'd0 && pix_y == 10'd0)
            phase <= phase_now;
    end

    // ---- 3) 假 RAM：同步读 1 拍（和真 BRAM 行为一致），内容 = walking-1 ----
    reg  [7:0]  rd_data;
    wire [9:0]  rd_addr;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) rd_data <= 8'h80;
        else        rd_data <= 8'h01 << ((rd_addr[2:0] + phase) & 3'd7);
    end

    // ---- 4) 渲染：窗口固定、关掉触发线/游标 ----
    wire [11:0] rgb;
    wave_render #(.STEP(STEP)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(10'd0),     // 窗口从 0 开始
        .trig_px(10'd999),      // 999 > 799，永不命中 → 不画橙线
        .cursor_x(10'd1023),    // 1023 > 799，永不命中 → 不画白线
        .hold(1'b1),
        .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    // ---- 5) 输出 ----
    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

    // 不关心游标/LED：把拨码/按键接到 LED（既满足 xdc 端口，又能"板子活着"自检）
    assign led           = sw;
    assign led_capturing = key_mode;
    assign led_captured  = key_left;
    assign led_hold      = key_right;

endmodule
