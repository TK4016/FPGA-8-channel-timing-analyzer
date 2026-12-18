`timescale 1ns / 1ps
//=====================================================================
// wave_render_x —— 外部源渲染（一屏 640 个样点，STEP=1）
//---------------------------------------------------------------------
// 最终 ext 版（top_ext_core）的外置渲染器；支持 NSAMP=640 的 4 处关键修改：
//   1) sidx 4 位 → 10 位（否则只画前 16 个点）
//   2) rd_addr 用 AW 位算 start_addr+sidx 再按 DEPTH 回卷（STEP=1 时不溢出）
//   3) 行首 sub <= (STEP==1) ? 0 : 1（否则 STEP=1 要数满 64 列才进一格）
//   4) 跳变竖线条件抽成 edge_col（STEP=1 直接画，否则没有竖边）
// 预触发版 ext 顶层传 DEPTH=1280/AW=11；其余逻辑（颜色 / 行号 / 两级流水线 /
// 竖线判据）与 wave_render 一致。
//=====================================================================
module wave_render_x #(
    parameter STEP   = 40,     // 每个样点占几列
    parameter NSAMP  = 16,     // 一屏样点数 = 640/STEP
    parameter ROW_H  = 60,     // 每通道行高 = 480/8
    parameter HI_OFF = 12,     // 高电平线在通道内第几行
    parameter LO_OFF = 42,     // 低电平线在通道内第几行
    parameter DEPTH  = 1280,   // 环形缓存深度（预触发版）；旧调用可显式传 640
    parameter AW     = 11      // 地址位宽（DEPTH=1280 时用 11）
)(
    input  wire          clk,
    input  wire          rst_n,
    input  wire          pix_en,       // 像素使能
    input  wire          disp_en,      // 可视区
    input  wire [9:0]    pix_x,        // 当前像素列
    input  wire [9:0]    pix_y,        // 当前像素行
    input  wire [AW-1:0] start_addr,   // 显示窗口起点
    input  wire [9:0]    trig_px,      // 触发点列
    input  wire [9:0]    cursor_x,     // 游标列
    input  wire          hold,         // 冻结标志（基本要求暂未用，保留接口）
    input  wire [7:0]    rd_data,      // 渲染读口数据（晚 1 拍）
    output reg  [AW-1:0] rd_addr,      // 渲染读口地址
    output reg  [11:0]   rgb           // 12 位色 {R,G,B} 各 4 位
);

    // ---- 1) 水平步进（只在 pix_en 时推进）----
    //   sidx 必须是 10 位：STEP=40 时一屏 16 个样点，但 STEP=1（外部信号要看
    //   640 个样点）时 NSAMP=640，4 位根本装不下（会只画前 16 个点）。
    reg [5:0]  sub;      // 0 ~ STEP-1
    reg [9:0]  sidx;     // 0 ~ NSAMP-1

    // ---- 2) 当前像素属于第几通道 / 通道内第几行（组合）----
    wire [2:0] ch;
    wire [5:0] row;
    assign ch  = pix_y / ROW_H;        // 0~7
    assign row = pix_y - ch * ROW_H;   // 0~59

    // ---- 3) 两级流水线（每个时钟都跑，不拿 pix_en 门控）----
    //   为什么要两级：rd_addr 是寄存器（晚 1 拍），BRAM 同步读又晚 1 拍，
    //   所以 rd_data 里的样点比"当前像素"晚 2 拍。把坐标/通道/行号/列内偏移
    //   也打两拍，rgb 才能和 rd_data 对齐。
    //   以前只打 1 拍：跳变竖线会画到"下一个样点块"的边界上，走马灯这种
    //   窄脉冲波形会多出一条悬空的竖线（tb 用 50% 方波看不出来）。
    reg       de_d,   de_d2,   cur_d,  cur_d2,  trig_d, trig_d2;
    reg [2:0] ch_d,   ch_d2;
    reg [5:0] row_d,  row_d2;
    reg [5:0] sub_d,  sub_d2;
    reg       lvl_d;                 // 上一个样点在本通道的电平
    wire      lvl = rd_data[ch_d2];  // 当前像素对应的样点电平（组合）

    // 【同步复位】rd_addr 直接驱动 BRAM 的读地址脚，异步复位会让 Vivado 报
    //   REQP-1840（复位期间地址脚乱跳，可能读坏内容，且不参与静态时序分析）。
    //   改成同步复位后地址只在时钟沿上变；对渲染没有影响（复位期间本来也不画像素）。
    wire [AW:0] rd_sum = {1'b0, start_addr} + {1'b0, sidx};   // AW+1 位算 (start_addr+sidx)

    always @(posedge clk) begin
        if (!rst_n) begin
            sub <= 6'd0; sidx <= 10'd0;
            rd_addr <= {AW{1'b0}};
        end else if (pix_en && disp_en) begin
            // 【行首必须归零】sub/sidx 如果一路数过行消隐（800-640=160 列 = 4 个样点），
            // 下一行就会从第 3/4 个样点开始：画面按行错位，而且每帧又累计 4 个样点，
            // 看起来就是"波不动但一直闪、长得也不对"。这是上板才暴露的 bug。
            if (pix_x == 10'd0) begin
                // STEP>1：第 0 列已经算掉，sub 从 1 开始
                // STEP=1：一个样点就 1 列，sub 必须保持 0（否则要数满 64 列才进一格）
                sub     <= (STEP == 1) ? 6'd0 : 6'd1;
                sidx    <= 10'd0;
                rd_addr <= start_addr;    // 行首固定读窗口第 0 个样点
            end else begin
                // 步进 + 读地址（读当前样点，晚 1 拍回来，地址环形回绕）
                if (sub == STEP - 1) begin
                    sub  <= 6'd0;
                    sidx <= (sidx == NSAMP - 1) ? 10'd0 : sidx + 1'b1;
                end else
                    sub <= sub + 1'b1;
                // 用 AW+1 位算 (start_addr + sidx) 再环形回绕，STEP=1 时也不会溢出
                rd_addr <= (rd_sum >= DEPTH) ? (rd_sum - DEPTH) : rd_sum[AW-1:0];
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            de_d <= 1'b0;   de_d2 <= 1'b0;
            cur_d <= 1'b0;  cur_d2 <= 1'b0;
            trig_d <= 1'b0; trig_d2 <= 1'b0;
            ch_d <= 3'd0;   ch_d2 <= 3'd0;
            row_d <= 6'd0;  row_d2 <= 6'd0;
            sub_d <= 6'd0;  sub_d2 <= 6'd0;
            lvl_d <= 1'b0;
        end else begin
            // 第一级：把当前像素的属性打一拍
            de_d   <= disp_en;
            cur_d  <= (pix_x == cursor_x);
            trig_d <= (pix_x == trig_px);
            ch_d   <= ch;
            row_d  <= row;
            sub_d  <= sub;
            // 第二级：与 BRAM 的 2 拍读延迟对齐
            de_d2   <= de_d;
            cur_d2  <= cur_d;
            trig_d2 <= trig_d;
            ch_d2   <= ch_d;
            row_d2  <= row_d;
            sub_d2  <= sub_d;
            // 样点最后一列：把本样点电平记进 lvl_d，下一块开头拿它做比较
            if (pix_en && sub_d2 == STEP - 1)
                lvl_d <= rd_data[ch_d2];
        end
    end

    // ---- 4) 通道颜色（8 通道各一种）----
    reg [11:0] ch_color;
    always @(*) begin
        case (ch_d2)
            3'd0: ch_color = 12'h0F0;   // 绿
            3'd1: ch_color = 12'h0FF;   // 青
            3'd2: ch_color = 12'hFF0;   // 黄
            3'd3: ch_color = 12'hF0F;   // 紫
            3'd4: ch_color = 12'hF00;   // 红
            3'd5: ch_color = 12'h00F;   // 蓝
            3'd6: ch_color = 12'h0CC;   // 浅蓝（避免和游标白冲突）
            default: ch_color = 12'h888; // 灰
        endcase
    end

    // 跳变竖线画在哪一列：
    //   STEP>1：画在每个样点块的第 1 列（sub_d2==1，rd_data 比地址晚 1 拍，见上）
    //   STEP=1：一个样点就 1 列，没有"块内偏移"，跳变那列直接画
    wire edge_col = (STEP == 1) ? 1'b1 : (sub_d2 == 6'd1);

    // ---- 5) 画像素（组合逻辑）----
    always @(*) begin
        if (!de_d2)
            rgb = 12'h000;                                   // 消隐区：黑
        else if (cur_d2)
            rgb = 12'hFFF;                                   // 游标：白（最优先）
        else if (trig_d2)
            rgb = 12'hF80;                                   // 触发标线：橙
        else if (row_d2 == HI_OFF && lvl)
            rgb = ch_color;                                  // 高电平横线
        else if (row_d2 == LO_OFF && !lvl)
            rgb = ch_color;                                  // 低电平横线
        else if (lvl != lvl_d && edge_col && row_d2 >= HI_OFF && row_d2 <= LO_OFF)
            rgb = ch_color;                                  // 跳变竖线：1 像素宽
        else
            rgb = 12'h000;
    end

endmodule
