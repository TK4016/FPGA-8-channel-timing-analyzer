`timescale 1ns / 1ps
//=====================================================================
// top_smoke_roll —— 最小"滚动显示"冒烟版（上电就动，没有别的功能）
//---------------------------------------------------------------------
// 目的：只验证一件事 —— 内测源（walking-1，8 路）在 VGA 上**看得见地在动**。
//       没有触发、没有捕获、没有游标、没有橙线、没有按键、没有拨码。
//
// 为什么单独做这一版（"一直静止"的根因）：
//   1) 主线里只要捕获成功就 wr_en=0，画面本来就该定格 —— 那是设计行为，不是 bug。
//   2) 就算让它自由滚写，100kHz 采样配 60Hz 帧率，一帧（16.7ms）里写指针要走
//      1670 个样点；而且 walking-1 的写入相位与写地址同步前进（640 又是 8 的整数倍），
//      RAM 里每个地址的内容在时间上**几乎不变** → 屏幕上呈现的是固定摩尔纹，
//      看起来就是"一直静止的花屏"，不是"滚动"。
//   → 结论：想看到运动，采样节拍必须和屏幕帧同步。本版用**帧同步采样**：
//     每 FRAMES_PER_SAMPLE 帧采 1 个样点，写进真环形缓存；
//     显示窗口 = 最近 16 个样点，每帧整体左移 40px → 肉眼看到稳定滚动。
//
// 参数（改这几个就能调"滚多快"）：
//   FRAMES_PER_SAMPLE = 1 → 60 样点/秒，16 点一屏 → 0.27 s 滚一屏（快）
//                       4 → 15 样点/秒 → 1.07 s 滚一屏（推荐起步）
//                       8 → 7.5 样点/秒 → 2.1 s 滚一屏（慢，看得最清楚）
//   STEP = 40  → 1 个样点占 40 列，一屏 16 个样点（= 2 个 walking-1 周期）
//
// 关键实现点（主线将来也该这么改）：
//   显示窗口起点 base **只在帧首锁存一次**，一帧之内不变。
//   否则 start_addr 在行扫描中途变（自由滚写时每 10µs 变一次），屏幕上会出现
//   竖向撕裂 —— 这才是之前"滚动时画面诡异"的直接原因。
//
// 画面上应该看到什么（正常标准）：
//   · 8 条水平线（8 个通道），每条上有一串窄脉冲；
//   · 整幅图**匀速向左移动**，每帧 40px，不抖、不撕、不闪；
//   · 8 个 LED 显示当前样点的 8 路电平（一个 1 在 8 个灯之间轮流走）。
//=====================================================================
module top_smoke_roll #(
    parameter STEP              = 40,        // 1 个样点占几列
    parameter DEPTH             = 640,       // 环形缓存深度
    parameter NSAMP             = 640 / STEP,// 一屏几个样点（40 → 16）
    parameter FRAMES_PER_SAMPLE = 4           // 每几帧采 1 个样点（1=最快，8=最慢；上板默认 4）
)(
    input  wire       clk,        // 100MHz（P17）
    input  wire       rst_n,      // S6/P15，低有效
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [7:0] led         // 8 个 LED = 当前样点的 8 路电平（看它就知道在动）
);

    //=================================================================
    // 1) VGA 时序（640x480@60，单时钟 + pix_en）
    //=================================================================
    wire        pix_en, disp_en;
    wire [9:0]  pix_x, pix_y;
    vga_timing u_vga (
        .clk_100m(clk), .rst_n(rst_n),
        .hsync(vga_hs), .vsync(vga_vs),
        .pix_x(pix_x), .pix_y(pix_y),
        .disp_en(disp_en), .pix_en(pix_en)
    );

    // 帧首：每帧只出现一拍的标记
    wire frame_start = pix_en && (pix_x == 10'd0) && (pix_y == 10'd0);

    //=================================================================
    // 2) 帧同步采样节拍：每 FRAMES_PER_SAMPLE 帧出一个 sample_en
    //=================================================================
    reg [7:0] fcnt;
    reg       sample_en;

    always @(posedge clk) begin
        if (!rst_n) begin
            fcnt      <= 8'd0;
            sample_en <= 1'b0;
        end else begin
            sample_en <= 1'b0;                       // 默认不出节拍
            if (frame_start) begin
                if (fcnt >= FRAMES_PER_SAMPLE - 1) begin
                    fcnt      <= 8'd0;
                    sample_en <= 1'b1;               // 这一帧采一个点
                end else
                    fcnt <= fcnt + 1'b1;
            end
        end
    end

    //=================================================================
    // 3) 内测源：walking-1（每采一个点右移一位）
    //=================================================================
    reg [7:0] sig;
    always @(posedge clk) begin
        if (!rst_n)          sig <= 8'h80;
        else if (sample_en)  sig <= {sig[0], sig[7:1]};
    end

    //=================================================================
    // 4) 环形缓存：真 BRAM，每采一个点写一格（这就是"采集"）
    //=================================================================
    (* ram_style = "block" *)
    reg [7:0] mem [0:DEPTH-1];

    reg [9:0] wr_addr;
    always @(posedge clk) begin
        if (!rst_n)
            wr_addr <= 10'd0;
        else if (sample_en)
            wr_addr <= (wr_addr == DEPTH - 1) ? 10'd0 : wr_addr + 1'b1;
    end

    always @(posedge clk) begin
        if (sample_en)
            mem[wr_addr] <= sig;
    end

    //=================================================================
    // 5) 显示窗口起点：帧首锁存（★消撕裂的关键）
    //    窗口 = 最近 NSAMP 个样点：base = wr_addr - NSAMP（环形）
    //=================================================================
    wire [10:0] base_sum = {1'b0, wr_addr} + (11'd640 - NSAMP);
    wire [9:0]  base_now = (base_sum >= 11'd640) ? (base_sum - 11'd640)
                                                 : base_sum[9:0];

    reg [9:0] base;
    always @(posedge clk) begin
        if (!rst_n)            base <= 10'd0;
        else if (frame_start)  base <= base_now;      // ★一帧只变一次
    end

    //=================================================================
    // 6) 渲染（复用主线 wave_render：8 路波形；不画游标/橙线）
    //=================================================================
    wire [9:0]  rd_addr;
    reg  [7:0]  rd_data;

    always @(posedge clk) begin
        rd_data <= mem[rd_addr];
    end

    wire [11:0] rgb;
    wave_render #(.STEP(STEP), .NSAMP(NSAMP)) u_wave (
        .clk(clk), .rst_n(rst_n),
        .pix_en(pix_en), .disp_en(disp_en),
        .pix_x(pix_x), .pix_y(pix_y),
        .start_addr(base),
        .trig_px(10'd999),        // >799 → 永不命中，不画橙线
        .cursor_x(10'd1023),      // >799 → 永不命中，不画白线
        .hold(1'b0),
        .rd_data(rd_data), .rd_addr(rd_addr), .rgb(rgb)
    );

    //=================================================================
    // 7) 输出
    //=================================================================
    assign vga_r = rgb[11:8];
    assign vga_g = rgb[7:4];
    assign vga_b = rgb[3:0];

    assign led   = sig;           // 8 个 LED = 当前样点（应该一个灯在轮流走）

endmodule
