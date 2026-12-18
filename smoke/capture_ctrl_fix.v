`timescale 1ns / 1ps
//=====================================================================
// capture_ctrl —— 捕获状态机（"什么时候录、录多少、录完停"）
//---------------------------------------------------------------------
// 【修复版】加 started 门控：
//   复位后 shift_gen 的 sig_out=0x80 是一个"没有 shift_en 的幽灵样点"，
//   trigger_compare 会在它上面立刻产生 trig_pulse；但它从没被写进 RAM，
//   导致采集只写 639 个点、窗口里有一个 0x00。
//   修法：只有发生过至少一次 sample_en（shift_en）之后，才允许触发。
//=====================================================================
module capture_ctrl #(
    parameter DEPTH = 640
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

    localparam IDLE    = 2'd0;
    localparam CAPTURE = 2'd1;
    localparam DONE    = 2'd2;

    reg [1:0]  state;
    reg [9:0]  sample_cnt;

    // ---- 门控：至少出现过一次采样节拍，才认为信号源"已经动起来了" ----
    reg started;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)         started <= 1'b0;
        else if (sample_en) started <= 1'b1;
    end
    wire trig_ok = trig_pulse & started;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            sample_cnt <= 10'd0;
            wr_en      <= 1'b0;
            capturing  <= 1'b0;
            captured   <= 1'b0;
        end else if (restart) begin
            state      <= IDLE;
            sample_cnt <= 10'd0;
            wr_en      <= 1'b0;
            capturing  <= 1'b0;
            captured   <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    wr_en     <= sample_en;
                    capturing <= 1'b0;
                    if (trig_ok) begin           // ← 只认"真实样点"的触发
                        state      <= CAPTURE;
                        capturing  <= 1'b1;
                        sample_cnt <= DEPTH - 2;
                    end
                end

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

                DONE: begin
                    wr_en    <= 1'b0;
                    captured <= 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
