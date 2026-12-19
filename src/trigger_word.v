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
//   收成一份之后，顶层只是“传参数/传模式位”，不再是几份手抄的逻辑。
//
// 参数和输入各管一件事（互相独立，别混）：
//   REVERSE     : 拨码位序。EGO1.xdc 里 sw[0]=R1=丝印 SW7（反序），
//                 1 = 翻成 tw[k] 对应丝印 SW(k)；
//                 ⚠ 等 EGO1.xdc 那 8 行改成顺位后，必须改回 0，否则双重翻转。
//   STRICT      : 编译期强制严格（1）；合并版 top_merged 用 STRICT=0，
//                 运行时由 strict_dip（T5）选择；实际是 strict_use=STRICT|strict_stable。
//   ZERO_TO_80  : 严格时全 0 是否回落 0x80（三档组合与原设计一致）。
//   RESTART_CNT : 触发字/模式稳定多少拍才算“换了触发字/模式”（10ms@100MHz）。
//   strict_dip  : 运行时模式输入，0=宽松（非 one-hot 回落 0x80），1=严格
//                 （非 one-hot 保留原值，内置 walking-1 永不命中）。
//
// 本模块只做四件事，不碰采集、不碰显示：
//   1) 触发字拨码 + strict_dip 两级同步（异步输入，消亚稳态）
//   2) (可选)位序 → one-hot 判定 → 触发字（带 STRICT/strict_dip 回落）
//   3) 触发字/模式一起做稳定计数 → restart 脉冲 + 稳定值有效标志
//   4) 换字或换模式确认后，用 restart 让 capture_ctrl 重新武装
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
    parameter STRICT      = 1'b0,      // 编译期强制严格（1）；运行时由 strict_dip 控制
    parameter ZERO_TO_80  = 1'b1,      // STRICT=1 时：拨码全 0 是否仍按 0x80 触发
    parameter RESTART_CNT = 999_999    // 拨码/模式稳定多少拍才算确认（10ms@100MHz）
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sw,              // 8 个拨码（原始、未同步）
    input  wire       strict_dip,      // 运行时模式：0=宽松，1=严格（异步 DIP，内部同步）
    output wire [7:0] tw,              // 触发字（已同步、已定有效性）→ trigger_compare
    output wire [7:0] sw_sync,         // 稳定后的原始拨码（10ms 去抖；外部模式也用它）
    output wire       one_hot,         // 拨码（位序处理后）是否恰好一位为 1
    output wire       restart          // 换字/换模式确认后 1 拍脉冲；过渡期持续拉高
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
    // 运行期 strict/unstrict 模式 DIP：同样两级同步，并和 8 位触发字一起做稳定确认
    reg strict_s1, strict_s2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            strict_s1 <= 1'b0;
            strict_s2 <= 1'b0;
        end else begin
            strict_s1 <= strict_dip;
            strict_s2 <= strict_s1;
        end
    end
    reg [19:0] sw_cnt;
    reg  [7:0] sw_stable;
    reg  [7:0] sw_s2_d;
    reg        strict_s2_d;
    reg        strict_stable;
    reg        sw_valid;
    reg        restart_r;

    // 把触发字和模式位合并成一个稳定检测域：任意一位变化都重新计数，
    // 确认后同时更新 sw_stable / strict_stable 并触发 restart。
    wire [8:0] cfg_s2     = {strict_s2, sw_s2};
    wire [8:0] cfg_s2_d   = {strict_s2_d, sw_s2_d};
    wire [8:0] cfg_stable = {strict_stable, sw_stable};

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

    // 旧 top_strict 用 STRICT=1 强制严格；合并版 top 用 STRICT=0，
    // 由稳定后的 T5 拨码（strict_stable）在运行时选择。
    wire strict_use = STRICT | strict_stable;
    assign tw = strict_use ? tw_strict
                           : (one_hot ? tw_seq : 8'h80);

    //-----------------------------------------------------------------
    // 3) 拨码稳定 RESTART_CNT 拍 → 更新 sw_stable 并出 restart 脉冲
    //    采完之后再拨拨码，capture_ctrl 已经停在 DONE 不会理新触发字，
    //    所以这里检测拨码变化并自动重采；顺便把拨码抖动滤掉。
    //    sw_stable 在 restart_r 同一拍更新 → tw 与 restart 同步生效。
    //-----------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_cnt        <= 20'd0;
            sw_stable     <= 8'd0;
            sw_s2_d       <= 8'd0;
            strict_s2_d   <= 1'b0;
            strict_stable <= 1'b0;
            sw_valid      <= 1'b0;
            restart_r     <= 1'b0;
        end else begin
            sw_s2_d       <= sw_s2;
            strict_s2_d   <= strict_s2;
            restart_r     <= 1'b0;
            // 触发字或模式任意一位变化都清零稳定计数：
            // 必须连续 RESTART_CNT 拍不变才算稳定。
            if (cfg_s2 != cfg_s2_d) begin
                sw_cnt <= 20'd0;
            end else if (sw_cnt == RESTART_CNT - 1) begin
                sw_cnt <= 20'd0;
                // 复位后第一次稳定确认（即使稳定的值就是 0）或正式换字/换模式：
                if (!sw_valid || (cfg_s2 != cfg_stable)) begin
                    sw_stable     <= sw_s2;
                    strict_stable <= strict_s2;
                    sw_valid      <= 1'b1;
                    restart_r     <= 1'b1;
                end
            end else begin
                sw_cnt <= sw_cnt + 1'b1;
            end
        end
    end

    // 只有“已经确认过稳定字/模式”且“当前同步码就是稳定值”时才允许触发。
    // 注意这里用 restart 电平压住 capture_ctrl：上电/换字/换模式期间一直复采集态，
    // 不是等 10ms 后才补一个脉冲——那样过渡态早已可能被采样进去了。
    wire tw_valid = sw_valid & (cfg_s2 == cfg_stable);
    assign restart = restart_r | ~tw_valid;

endmodule
