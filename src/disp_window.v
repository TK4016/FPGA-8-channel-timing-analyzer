`timescale 1ns / 1ps
//=====================================================================
// disp_window —— 显示窗口起点（把"滚动的画面"变干净的唯一开关）
//---------------------------------------------------------------------
// 为什么需要它：
//   1) 自由滚写时，窗口起点如果直接跟着 wr_addr 走（每 10µs 变一次），
//      而行扫描要 25.6µs 才扫完一行 → 一帧之内窗口变了 ~1670 次，
//      屏幕上就是"竖向撕裂 + 一堆假跳变"，也就是之前看到的"脏"画面。
//      本模块把窗口起点**只在帧首锁存一次**，一帧之内绝不改变 → 不撕。
//   2) 但只锁存还不够：一帧跳 1670 个样点，相邻帧图案相对跳 1670 mod 8 = 6 个样点
//      （≈240px），眼睛看到的仍然是"定格的花屏"，不是"滚动"。
//      所以在**未冻结**时，让窗口每 ROLL_FRAMES 帧只前进 1 个样点
//      → 每帧左移 40px，匀速滚动，1.07s 滚一屏（ROLL_FRAMES=4）。
//   3) 一旦 hold=1（捕获完成），窗口立刻改为 start_addr（捕获窗口），
//      之后整帧稳定 → 就是我们熟悉的"定格波形"。
//
// 接口：
//   frame_start : VGA 帧首单拍（pix_en && pix_x==0 && pix_y==0）
//   hold        : 1 = 已冻结，窗口跟 start_addr
//   start_addr  : 捕获模块给的窗口起点（冻结时用）
//   base        : 实际送渲染/游标读口的窗口起点
//=====================================================================
module disp_window #(
    parameter DEPTH       = 640,   // 环形缓存深度
    parameter ROLL_FRAMES = 4,     // 每几帧滚 1 个样点：1=60 点/秒，4=15 点/秒，8=7.5 点/秒
    parameter AW          = 10     // 地址位宽；1280 深度时用 11
)(
    input  wire          clk,
    input  wire          rst_n,
    input  wire          frame_start,
    input  wire          hold,
    input  wire [AW-1:0] start_addr,
    output reg  [AW-1:0] base
);

    // ---- 滚动节拍：每 ROLL_FRAMES 帧一个 tick ----
    reg [7:0] fcnt;
    wire roll_tick = frame_start && (fcnt >= ROLL_FRAMES - 1);

    always @(posedge clk) begin
        if (!rst_n)            fcnt <= 8'd0;
        else if (frame_start)  fcnt <= roll_tick ? 8'd0 : fcnt + 1'b1;
    end

    // ---- 窗口起点：只在帧首更新，一帧之内不动 ----
    always @(posedge clk) begin
        if (!rst_n)
            base <= {AW{1'b0}};
        else if (frame_start) begin
            if (hold)
                base <= start_addr;                            // 冻结：锁定捕获窗口
            else if (roll_tick)
                base <= (base == DEPTH - 1) ? {AW{1'b0}} : base + 1'b1;  // 慢滚：每 ROLL_FRAMES 帧 +1
        end
    end

endmodule
