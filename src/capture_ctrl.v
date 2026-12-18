`timescale 1ns / 1ps
//=====================================================================
// capture_ctrl —— 捕获状态机（"什么时候录、录多少、录完停"）
//---------------------------------------------------------------------
// 功能：平时自由滚写（环形缓存一直循环更新）；收到触发脉冲
//       trig_pulse 后，再写满 DEPTH 个样点，然后停笔冻结（captured=1）。
//       预触发版 RAM 是 1280 深、DEPTH 仍为 640：触发后再写 640 点，
//       另外 640 点历史留在 RAM 里，供右/中触发窗口回看。
// 架构：三段式状态机 IDLE → CAPTURE → DONE。
//
// 【2026-11-21 §21 修复】加 started 门控：
//   复位后 shift_gen 的 sig_out=0x80 是一个"没有 shift_en 的幽灵样点"，
//   trigger_compare 会在它上面立刻产生 trig_pulse；但它从没被采样节拍写进 RAM，
//   导致采集只写 639 个点、窗口里有一个 0x00（上板现象：最后一行少一个波、
//   游标挪到那一列 8 个 LED 全灭）。
//   修法：只有发生过至少一次 sample_en 之后才允许触发，触发点必然落在真实样点上。
//
// 【2026-11-21 §22】复位改同步：本模块的 wr_en 直接驱动 BRAM 的 ENARDEN 使能脚，
//   异步复位会让 Vivado 报 REQP-1840（复位期间使能脚乱跳，可能写坏存储内容，
//   且复位路径不参与静态时序分析）。改成同步复位后 DRC 清零，功能不变
//   （复位按下的那几拍 wr_en 保持 0，本来也不写）。
//=====================================================================
module capture_ctrl #(
    parameter DEPTH    = 640,
    parameter HIST_MIN = 0       // 触发前至少已采多少个有效历史点（预触发版用 640）
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       sample_en,   // 采样节拍（= shift_en，100kHz）
    input  wire       trig_pulse,  // 触发脉冲（trigger_compare 给）
    input  wire       restart,     // 触发字变了：重新开始采集（不用按 S6）
    output reg        wr_en,       // 写使能：1 = 写 RAM
    output reg        capturing,   // 1 = 正在采
    output reg        captured     // 1 = 已采满、已冻结
);

    localparam IDLE    = 2'd0;   // 等触发：自由滚写
    localparam CAPTURE = 2'd1;   // 触发后：采满 640 点
    localparam DONE    = 2'd2;   // 冻结

    reg [1:0]  state;            // 当前状态
    reg [9:0]  sample_cnt;       // 计数已采了几个点（10 位，够数到 639）

    // ---- 门控 1：至少出现过一次采样节拍，才认为信号源"已经动起来了" ----
    reg started;
    always @(posedge clk) begin
        if (!rst_n)         started <= 1'b0;
        else if (sample_en) started <= 1'b1;
    end

    // ---- 门控 2：预触发历史已填满 ----
    //   预触发版（HIST_MIN=640）里，触发前窗口最长要回看 639 个点；复位/换字/
    //   换源后存储器内容还没被新数据写满时，禁止触发，避免右触发窗口里出现
    //   复位值或上一次采集留下的旧点。旧顶层不传参数，HIST_MIN=0 保持原行为。
    reg [10:0] hist_cnt;
    always @(posedge clk) begin
        if (!rst_n || restart)
            hist_cnt <= 11'd0;
        else if (sample_en && (hist_cnt < HIST_MIN))
            hist_cnt <= hist_cnt + 1'b1;
    end
    wire hist_ready = (HIST_MIN == 0) ? 1'b1 : (hist_cnt >= HIST_MIN);

    wire trig_ok = trig_pulse & started & hist_ready;  // ← 只认"真实样点且历史有效"的触发

    always @(posedge clk) begin
        if (!rst_n) begin
            state      <= IDLE;
            sample_cnt <= 10'd0;
            wr_en      <= 1'b0;
            capturing  <= 1'b0;
            captured   <= 1'b0;
        end else if (restart) begin
            // 拨码/触发字变了：直接回 IDLE 重新滚写，等下一次匹配
            state      <= IDLE;
            sample_cnt <= 10'd0;
            wr_en      <= 1'b0;
            capturing  <= 1'b0;
            captured   <= 1'b0;
        end else begin
            case (state)
                // ---- 等触发：环形缓存一直滚着写 ----
                IDLE: begin
                    wr_en     <= sample_en;      // 平时也写，旧数据不断被覆盖
                    capturing <= 1'b0;
                    if (trig_ok) begin           // 触发脉冲到（且源已经动过）
                        state      <= CAPTURE;
                        capturing  <= 1'b1;
                        sample_cnt <= DEPTH - 2; // 再采 639 拍（触发那拍已写入 1 拍）
                    end
                end

                // ---- 触发后：继续写，数满 640 点就停 ----
                CAPTURE: begin
                    wr_en <= sample_en;
                    if (sample_en) begin
                        if (sample_cnt == 10'd0) begin
                            state     <= DONE;
                            capturing <= 1'b0;
                            captured  <= 1'b1;
                        end else
                            sample_cnt <= sample_cnt - 1'b1;
                    end
                end

                // ---- 冻结：停笔，画面定格 ----
                DONE: begin
                    wr_en    <= 1'b0;            // 不再写，RAM 内容锁死
                    captured <= 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
