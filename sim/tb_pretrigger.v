`timescale 1ns / 1ps
//=====================================================================
// tb_pretrigger —— 1280 深度缓存的“真预触发”验证
//---------------------------------------------------------------------
// 外部源用 8 位计数器，每个采样节拍 +1（非 walking-1，640 不是周期的整数倍）。
// 触发后故意冻结，再切换 S2 的 左/中/右 三种位置，逐个检查：
//   window[j] == 触发前/后第 j 个真实采样值
// 对旧的 640 深度实现，右/中模式的“预触发段”会被覆盖成触发后的数据，这里会 FAIL。
//=====================================================================
module tb_pretrigger;
    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg        rst_n = 1'b0;
    reg  [7:0] sw = 8'h40;          // 外部源触发字
    reg        key_mode = 1'b0;
    reg        key_left = 1'b0;
    reg        key_right = 1'b0;
    reg        key_src = 1'b0;
    reg        key_clk = 1'b0;
    reg        dip_cont = 1'b0;
    reg  [7:0] ext_in = 8'h00;

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;
    wire        led_capturing, led_captured, led_hold;

    top_ext_core #(
        .TRIG_STRICT        (1'b0),
        .ZERO_TO_80         (1'b1),
        .USE_EXT_DEFAULT    (1'b1),   // 上电直接外部源
        .STEP_INT           (40),
        .ROLL_FRAMES        (4),
        .AUTO_HOLD_CNT      (200),
        .KEY_DEBOUNCE_CNT   (4),
        .KEY_PRESS_LEVEL    (1'b1),
        .KEY_REPEAT_DELAY   (100),
        .KEY_REPEAT_INTERVAL(50),
        .TW_RESTART_CNT     (8),
        .DIV_100K           (4),
        .DIV_50K            (8),
        .DIV_20K            (20)
    ) dut (
        .clk(clk), .rst_n(rst_n), .sw(sw), .strict_dip(1'b0),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .key_src(key_src), .key_clk(key_clk), .dip_cont(dip_cont),
        .ext_in(ext_in), .freq_sel(3'b000),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    integer errors = 0;

    // 每个采样节拍让外部计数器 +1（输入同步有 2 拍延迟，但每个样点值仍唯一）
    always @(posedge clk) begin
        if (!rst_n)             ext_in <= 8'h00;
        else if (dut.shift_en)  ext_in <= ext_in + 1'b1;
    end

    // 记录“真正被写进 RAM 的样点序列”：
    //   restart_all 为高时 capture_ctrl 的 wr_en=0（不写 RAM），所以不记录；
    //   写地址从 0 开始，样点序号 k 对应 RAM 地址 k % 1280。
    integer sample_count;
    integer trig_index;
    reg [7:0] sampled [0:8191];
    reg [1:0] state_d;

    always @(posedge clk) begin
        if (!rst_n) begin
            sample_count <= 0;
            trig_index   <= -1;
            state_d      <= 2'd0;
        end else begin
            state_d <= dut.u_ctrl.state;
            if (dut.shift_en && !dut.restart_all) begin
                sampled[sample_count] <= dut.din;
                sample_count <= sample_count + 1;
            end
            // IDLE -> CAPTURE 的那一拍：当前 sample_count-1 就是触发样点序号
            if (dut.u_ctrl.state == 2'd1 && state_d != 2'd1)
                trig_index <= sample_count - 1;
        end
    end

    task press_mode;
        begin
            key_mode = 1'b1;
            repeat (20) @(posedge clk);
            key_mode = 1'b0;
            repeat (20) @(posedge clk);
        end
    endtask

    task check_window(input integer offset, input [255:0] tag);
        integer j;
        integer idx;
        integer addr;
        integer bad;
        reg [7:0] exp;
        begin
            bad = 0;
            if (dut.start_addr !== ((trig_index - offset + 1280) % 1280)) begin
                errors = errors + 1;
                $display("FAIL %0s: start_addr=%0d, expect %0d",
                         tag, dut.start_addr, (trig_index - offset + 1280) % 1280);
            end
            for (j = 0; j < 640; j = j + 1) begin
                idx  = trig_index - offset + j;
                addr = idx % 1280;
                exp  = sampled[idx];
                if (dut.u_ram.mem[addr] !== exp) begin
                    if (bad < 3)
                        $display("FAIL %0s: window[%0d] addr=%0d got=%h exp=%h (sample idx=%0d)",
                                 tag, j, addr, dut.u_ram.mem[addr], exp, idx);
                    bad = bad + 1;
                end
            end
            if (bad != 0) begin
                errors = errors + 1;
                $display("FAIL %0s: %0d/640 samples mismatch", tag, bad);
            end else begin
                $display("  ok : %0s window matches real pre/post samples (offset=%0d)", tag, offset);
            end
        end
    endtask

    initial begin
        rst_n = 1'b0;
        repeat (20) @(posedge clk);
        rst_n = 1'b1;

        wait (led_captured === 1'b1);
        repeat (5) @(posedge clk);

        if (trig_index < 639) begin
            errors = errors + 1;
            $display("FAIL: trigger at sample %0d, history too short", trig_index);
            $finish;
        end
        if ((trig_index + 640) % 1280 !== dut.wr_addr) begin
            errors = errors + 1;
            $display("FAIL: wr_addr=%0d, expect (T+640) mod 1280 = %0d",
                     dut.wr_addr, (trig_index + 640) % 1280);
        end
        $display("captured at T=%0d, wr_addr=%0d, start_addr=%0d",
                 trig_index, dut.wr_addr, dut.start_addr);

        // 复位默认模式 0（左）
        check_window(0, "LEFT");

        // S2 切到中（offset=320）
        press_mode;
        wait (dut.trig_mode == 2'd1);
        check_window(320, "CENTER");

        // S2 切到右（offset=639）
        press_mode;
        wait (dut.trig_mode == 2'd2);
        check_window(639, "RIGHT");

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #1_000_000;
        $display(">>> TIMEOUT");
        $finish;
    end
endmodule
