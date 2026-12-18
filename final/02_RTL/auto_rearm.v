`timescale 1ns / 1ps
//=====================================================================
// auto_rearm —— 连续采集模式：捕获后保持一段时间，再自动重新等触发
//---------------------------------------------------------------------
// 行为：
//   en=0（单次）：restart 永远为 0，capture_ctrl 采满后一直 DONE。
//   en=1（连续）：captured 保持 HOLD_CNT 拍后，在下一个 VGA 帧首
//                 输出 1 拍 restart，让 capture_ctrl 回 IDLE 重新等触发。
//
// 为什么要在帧首 restart：
//   避免在行扫描中途把画面从"冻结帧"切到"自由滚写"，造成撕裂。
//   最坏情况下多等一帧（16.7ms），肉眼几乎看不出来。
//
// 为什么 HOLD_CNT 要等：
//   capture_ctrl 一采满就把 captured 拉高；如果立刻 restart，
//   显示端还没来得及在帧首锁存这一帧。保持约 100ms 可以保证
//   每一帧新波形至少被完整显示一次。
//=====================================================================
module auto_rearm #(
    parameter HOLD_CNT = 10_000_000   // 100ms @100MHz
)(
    input  wire clk,
    input  wire rst_n,
    input  wire en_async,     // 连续模式开关（DIP，异步输入，本模块内同步）
    input  wire captured,     // 来自 capture_ctrl
    input  wire frame_start,  // VGA 帧首单拍
    output reg  restart       // 1 拍，接到 capture_ctrl.restart
);

    // DIP 是异步输入，先打两拍
    reg en_s1, en_s2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            en_s1 <= 1'b0;
            en_s2 <= 1'b0;
        end else begin
            en_s1 <= en_async;
            en_s2 <= en_s1;
        end
    end

    reg [31:0] cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt     <= 32'd0;
            restart <= 1'b0;
        end else begin
            restart <= 1'b0;

            if (!en_s2 || !captured) begin
                cnt <= 32'd0;
            end else if (cnt >= HOLD_CNT - 1) begin
                if (frame_start) begin
                    cnt     <= 32'd0;
                    restart <= 1'b1;
                end
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

endmodule
