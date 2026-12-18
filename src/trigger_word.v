`timescale 1ns / 1ps
//=====================================================================
// trigger_word —— 拨码 → 触发字（"拨码怎么变成触发字、什么时候重采"）
//---------------------------------------------------------------------
// 为什么单独成为一个模块：
//   这段逻辑原来在 src\top.v、smoke\top_smoke_acq.v、smoke\top_smoke_led.v
//   里各抄了一份，而且已经漂移：
//     · 冒烟版做拨码位序翻转，主线 top 不做 → 同一个拨码，LED/相位差几位；
//     · 冒烟版判“翻转后的值”是否 one-hot，主线判“原值”→ 两份口径不同；
//     · 稳定计数常量有的做成参数、有的写死 999_999。
//   收成一份之后，三个顶层只是“传参数”，不再是三份手抄的逻辑。
//
// 三个参数各管一件事（互相独立，别混）：
//   REVERSE     : 拨码位序。EGO1.xdc 里 sw[0]=R1=丝印 SW7（反序），
//                 1 = 翻成 tw[k] 对应丝印 SW(k)；
//                 ⚠ 等 EGO1.xdc 那 8 行改成顺位后，必须改回 0，否则双重翻转。
//   STRICT      : 触发字有效性（三档，靠两个参数组合出来）：
//                 STRICT=0                    → 非 one-hot 一律回落 0x80（最宽容，演示保底）
//                 STRICT=1 + ZERO_TO_80=1     → 只有"全 0"回落 0x80，其余非 one-hot 永不触发
//                                               （= "严格模式 + 上电保底"：拨码全关时也能出图，
//                                                 拨任何非法组合就一直在滚，能证明是真采集）
//                 STRICT=1 + ZERO_TO_80=0     → 连全 0 也不回落（最严格，上电拨码全关时画面不冻结）
//   RESTART_CNT : 拨码稳定多少拍算“换了触发字”→ 重新采集（10ms@100MHz）。
//
// 本模块只做三件事，不碰采集、不碰显示：
//   1) 拨码两级同步（异步输入，消亚稳态）
//   2) (可选)位序 → one-hot 判定 → 触发字（带 STRICT 回落）
//   3) 拨码稳定计数 → restart 单拍脉冲
//=====================================================================
module trigger_word #(
    parameter REVERSE     = 1'b0,      // 0 = tw = sw（沿用 EGO1.xdc 现状）；1 = 位序翻转
    parameter STRICT      = 1'b0,      // 0 = 非 one-hot 回落 0x80；1 = 严格（见下）
    parameter ZERO_TO_80  = 1'b1,      // STRICT=1 时：拨码全 0 是否仍按 0x80 触发
    parameter RESTART_CNT = 999_999    // 拨码稳定多少拍算换字（10ms@100MHz）
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,              // 8 个拨码（原始、未同步）
    output wire [7:0] tw,              // 触发字（已同步、已定有效性）→ trigger_compare
    output wire [7:0] sw_sync,         // 同步后的原始拨码（调试/自检用）
    output wire       one_hot,         // 拨码（位序处理后）是否恰好一位为 1
    output wire       restart          // 触发字变了（稳定后）→ 重新采集，1 拍脉冲
);

    //-----------------------------------------------------------------
    // 1) 两级同步：拨码是异步输入，不能直接进状态机
    //-----------------------------------------------------------------
    reg [7:0] sw_s1, sw_s2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_s1 <= 8'd0;
            sw_s2 <= 8'd0;
        end else begin
            sw_s1 <= sw;
            sw_s2 <= sw_s1;
        end
    end
    assign sw_sync = sw_s2;

    //-----------------------------------------------------------------
    // 2) 位序（可选）→ one-hot 判定 → 触发字
    //-----------------------------------------------------------------
    wire [7:0] tw_seq = REVERSE
        ? { sw_s2[0], sw_s2[1], sw_s2[2], sw_s2[3],
            sw_s2[4], sw_s2[5], sw_s2[6], sw_s2[7] }
        : sw_s2;

    // 恰好一位为 1：非 0 且 (v & (v-1)) == 0
    assign one_hot = (tw_seq != 8'd0) && ((tw_seq & (tw_seq - 8'd1)) == 8'd0);

    // 内置源是 walking-1，只有 one-hot 触发字才会命中。
    //   STRICT=0                    ：非 one-hot 回落 0x80（最宽容，画面总能定格）
    //   STRICT=1 + ZERO_TO_80=1     ：只有全 0 回落 0x80；其余非 one-hot 原样输出 → 永不命中
    //                                  （上电拨码全关时也能正常出图；拨非法组合则一直滚）
    //   STRICT=1 + ZERO_TO_80=0     ：严格到底，全 0 也不回落
    wire [7:0] tw_strict = (ZERO_TO_80 && (tw_seq == 8'd0)) ? 8'h80 : tw_seq;

    assign tw = STRICT ? tw_strict
                       : (one_hot ? tw_seq : 8'h80);

    //-----------------------------------------------------------------
    // 3) 拨码稳定 RESTART_CNT 拍 → restart 脉冲
    //    采完之后再拨拨码，capture_ctrl 已经停在 DONE 不会理新触发字，
    //    所以这里检测拨码变化并自动重采；顺便把拨码抖动滤掉。
    //-----------------------------------------------------------------
    reg [19:0] sw_cnt;
    reg  [7:0] sw_stable;
    reg        restart_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_cnt    <= 20'd0;
            sw_stable <= 8'd0;
            restart_r <= 1'b0;
        end else begin
            restart_r <= 1'b0;                 // 默认不出脉冲
            if (sw_s2 == sw_stable)
                sw_cnt <= 20'd0;               // 没变化（或抖回去了）
            else if (sw_cnt == RESTART_CNT - 1) begin
                sw_cnt    <= 20'd0;
                sw_stable <= sw_s2;            // 认这个新触发字
                restart_r <= 1'b1;             // 重新开始采集
            end else
                sw_cnt <= sw_cnt + 1'b1;
        end
    end
    assign restart = restart_r;

endmodule
