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
//   3) 拨码稳定计数 → restart 脉冲 + 稳定字有效标志
//
// 【修】触发字 tw 和 sw_sync 都改用稳定后的 sw_stable（连续 RESTART_CNT 拍不变
//   才更新），不再直接用两级同步的 sw_s2。原来 sw_s2 20ns 就跟着拨码变、restart
//   却要等 10ms，拨码切换途中经过的中间 one-hot（或全 0 回落的 0x80）会误触发一次
//   采集；等拨码最终回到 sw_stable 同一个值（如 0x0C）时又不产生 restart，冻结状态
//   清不掉。现在 tw 只在稳定后与 restart 同拍更新。
//   ★ 复位后还没有确认过任何稳定字时也禁止触发：tw_valid=0 会让 restart 保持高，
//     capture_ctrl 被压在 IDLE。否则在 sw_stable 还停在复位值 0 的 10ms 里，
//     tw=0x80（ZERO_TO_80 保底）又会被 walking-1 命中，非独热字上电也会先误捕获。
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
    output wire [7:0] sw_sync,         // 稳定后的原始拨码（10ms 去抖；外部模式也用它）
    output wire       one_hot,         // 拨码（位序处理后）是否恰好一位为 1
    output wire       restart          // 换字确认后 1 拍脉冲；未确认/过渡期持续拉高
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
    reg [19:0] sw_cnt;
    reg  [7:0] sw_stable;
    reg  [7:0] sw_s2_d;
    reg        sw_valid;
    reg        restart_r;

    // 输出的原始拨码也用稳定值：外部模式的触发字（src_select 里用 sw_sync）
    // 同样要避免拨码切换中途的毛刺。
    assign sw_sync = sw_stable;

    //-----------------------------------------------------------------
    // 2) 位序（可选）→ one-hot 判定 → 触发字
    //    tw_seq 用 sw_stable（10ms 去抖后的值），不用 sw_s2：
    //    拨码过渡态的中间一位/中间全 0 不会产生触发脉冲。
    //-----------------------------------------------------------------
    wire [7:0] tw_seq = REVERSE
        ? { sw_stable[0], sw_stable[1], sw_stable[2], sw_stable[3],
            sw_stable[4], sw_stable[5], sw_stable[6], sw_stable[7] }
        : sw_stable;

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
    // 3) 拨码稳定 RESTART_CNT 拍 → 更新 sw_stable 并出 restart 脉冲
    //    采完之后再拨拨码，capture_ctrl 已经停在 DONE 不会理新触发字，
    //    所以这里检测拨码变化并自动重采；顺便把拨码抖动滤掉。
    //    sw_stable 在 restart_r 同一拍更新 → tw 与 restart 同步生效。
    //-----------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_cnt    <= 20'd0;
            sw_stable <= 8'd0;
            sw_s2_d   <= 8'd0;
            sw_valid  <= 1'b0;
            restart_r <= 1'b0;
        end else begin
            sw_s2_d   <= sw_s2;
            restart_r <= 1'b0;
            // 任何一位变化都清零稳定计数：必须连续 RESTART_CNT 拍不变才算稳定。
            if (sw_s2 != sw_s2_d) begin
                sw_cnt <= 20'd0;
            end else if (sw_cnt == RESTART_CNT - 1) begin
                sw_cnt <= 20'd0;
                // 复位后第一次稳定确认（即使稳定的值就是 0）或正式换字：
                if (!sw_valid || (sw_s2 != sw_stable)) begin
                    sw_stable <= sw_s2;
                    sw_valid  <= 1'b1;
                    restart_r <= 1'b1;
                end
            end else begin
                sw_cnt <= sw_cnt + 1'b1;
            end
        end
    end

    // 只有“已经确认过稳定字”且“当前同步码就是稳定字”时才允许触发。
    // 注意这里用 restart 电平压住 capture_ctrl：上电/换字期间一直复采集态，
    // 不是等 10ms 后才补一个脉冲——那样过渡态早已可能被采样进去了。
    wire tw_valid = sw_valid & (sw_s2 == sw_stable);
    assign restart = restart_r | ~tw_valid;

endmodule
