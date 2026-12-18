`timescale 1ns / 1ps
//=====================================================================
// tb_key —— key_debounce 专项测试
//---------------------------------------------------------------------
// 验 4 件事：
//   ① 极性：EGO1 按键"按下=1"，按一下必须且只能出 1 个脉冲
//   ② 抖动：按下过程抖 4 次，只认稳定后的那一次
//   ③ 按住：一直按着不松，不能反复出脉冲
//   ④ 参数：PRESS_LEVEL=0 时低有效按键也能正常工作
// 仿真把 CNT_MAX 缩短到 10 拍（上板是 1_000_000 拍 = 10ms），否则要跑 10ms。
//=====================================================================
module tb_key();

    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;               // 100MHz

    localparam CNT = 10;                // 仿真用消抖时间

    // ---- DUT-1：高有效（EGO1 实物按键）----
    reg  key_hi = 1'b0;
    wire pulse_hi;
    key_debounce #(.CNT_MAX(CNT), .PRESS_LEVEL(1'b1)) dut_hi (
        .clk(clk), .rst_n(rst_n), .key_in(key_hi), .key_out(pulse_hi)
    );

    // ---- DUT-2：低有效（证明 PRESS_LEVEL 参数真的生效）----
    reg  key_lo = 1'b1;
    wire pulse_lo;
    key_debounce #(.CNT_MAX(CNT), .PRESS_LEVEL(1'b0)) dut_lo (
        .clk(clk), .rst_n(rst_n), .key_in(key_lo), .key_out(pulse_lo)
    );

    integer n_hi = 0;
    integer n_lo = 0;
    integer errors = 0;
    reg     hi_d = 1'b0;
    reg     lo_d = 1'b0;

    // 数脉冲，同时抓"脉冲不止 1 拍"的错
    always @(posedge clk) begin
        if (pulse_hi) n_hi = n_hi + 1;
        if (pulse_lo) n_lo = n_lo + 1;
        if (pulse_hi && hi_d) begin
            errors = errors + 1;
            $display("FAIL: pulse_hi 连续高 2 拍（应该是单拍脉冲）");
        end
        if (pulse_lo && lo_d) begin
            errors = errors + 1;
            $display("FAIL: pulse_lo 连续高 2 拍（应该是单拍脉冲）");
        end
        hi_d <= pulse_hi;
        lo_d <= pulse_lo;
    end

    task wait_clk(input integer n);
        begin repeat (n) @(posedge clk); end
    endtask

    task chk(input [8*64-1:0] name, input cond);
        begin
            if (cond !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL: %0s  (n_hi=%0d n_lo=%0d)", name, n_hi, n_lo);
            end else
                $display("  ok : %0s", name);
        end
    endtask

    initial begin
        #25 rst_n = 1'b1;
        wait_clk(20);
        chk("after reset : no pulse", (n_hi == 0) && (n_lo == 0));

        // ---- ① + ② 带抖动按一下 ----
        key_hi = 1'b1; #30;
        key_hi = 1'b0; #30;
        key_hi = 1'b1; #30;
        key_hi = 1'b0; #30;
        key_hi = 1'b1;                 // 稳定按下
        wait_clk(CNT + 5);
        chk("press with bounce -> exactly 1 pulse", n_hi == 1);

        // ---- ③ 一直按住 ----
        wait_clk(CNT * 5);
        chk("hold pressed -> no repeat pulse", n_hi == 1);

        // ---- 松开：不该出脉冲 ----
        key_hi = 1'b0;
        wait_clk(CNT * 3);
        chk("release -> no pulse", n_hi == 1);

        // ---- 比消抖时间短的毛刺：不该认 ----
        key_hi = 1'b1; wait_clk(3);
        key_hi = 1'b0; wait_clk(CNT * 3);
        chk("glitch < debounce time -> no pulse", n_hi == 1);

        // ---- 再按一次：第 2 个脉冲 ----
        key_hi = 1'b1;
        wait_clk(CNT + 5);
        chk("2nd press -> 2nd pulse", n_hi == 2);
        key_hi = 1'b0;
        wait_clk(CNT * 3);

        // ---- ④ 低有效按键 ----
        key_lo = 1'b0; #30;            // 按下（低有效）+ 抖动
        key_lo = 1'b1; #30;
        key_lo = 1'b0;
        wait_clk(CNT + 5);
        chk("PRESS_LEVEL=0: press -> pulse", n_lo == 1);
        wait_clk(CNT * 5);
        chk("PRESS_LEVEL=0: hold -> no repeat", n_lo == 1);
        key_lo = 1'b1;
        wait_clk(CNT * 3);
        chk("PRESS_LEVEL=0: release -> no pulse", n_lo == 1);

        if (errors == 0)
            $display(">>> PASS : 0 errors");
        else
            $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

endmodule
