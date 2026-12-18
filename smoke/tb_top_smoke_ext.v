`timescale 1ns / 1ps
//=====================================================================
// tb_top_smoke_ext —— 验证"严格模式 + 全 0 保底"这一档（内置源自测，不接外部）
//---------------------------------------------------------------------
// 期望：
//   sw=0x00            → tw=0x80 → 正常捕获、画面定格、窗口 640 个地址全写过
//   sw=0x0F（非 one-hot 非 0）→ tw=0x0F → 永不命中 → captured 恒 0（一直滚写）
//   sw=0x01            → 重新捕获
//=====================================================================
module tb_top_smoke_ext;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg         rst_n = 1'b0;
    reg  [7:0]  sw = 8'h00;
    reg         key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0, key_src = 1'b0;
    reg  [7:0]  ext_in = 8'h00;          // 本 tb 用内置源，外部不用

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;
    wire        led_capturing, led_captured, led_hold;

    top_smoke_ext #(
        .DIV(8), .KEY_DEBOUNCE_CNT(4),
        .KEY_REPEAT_DELAY(100), .KEY_REPEAT_INTERVAL(50),
        .USE_EXT_DEFAULT(1'b0),          // 内置源
        .TW_STRICT(1'b1),                // 严格：非 one-hot 不回落
        .TW_ZERO_TO_80(1'b1),            // 但全 0 按 0x80 处理
        .TW_RESTART_CNT(8)               // 拨码稳定 8 拍就 restart（仿真加速）
    ) dut (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .key_src(key_src), .ext_in(ext_in),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    integer errors = 0;
    integer k, unwritten;
    integer maxsidx, n;

    // 统计窗口里有多少个地址从没被写过（x = 没写过）
    task count_unwritten;
        begin
            unwritten = 0;
            for (k = 0; k < 640; k = k + 1)
                if (dut.u_ram.mem[k] === 8'hxx) unwritten = unwritten + 1;
        end
    endtask

    initial begin
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        //================ A) sw = 0x00 → 应按 0x80 触发 ================
        sw = 8'h00;
        repeat (20) @(posedge clk);
        if (dut.tw_internal !== 8'h80) begin
            errors = errors + 1;
            $display("FAIL: sw=0x00 时 tw 应 0x80，实际 0x%h", dut.tw_internal);
        end else
            $display("  ok : sw=0x00 → tw=0x80（全 0 保底）");

        wait (led_captured === 1'b1);
        repeat (6) @(posedge clk);
        count_unwritten;
        $display("A) captured=%b start_addr=%0d  wr_addr=%0d  未写过的地址数=%0d",
                 led_captured, dut.start_addr, dut.wr_addr, unwritten);
        $display("   window[0]=%h window[1]=%h window[8]=%h   led=%h",
                 dut.u_ram.mem[dut.start_addr],
                 dut.u_ram.mem[(dut.start_addr + 1) % 640],
                 dut.u_ram.mem[(dut.start_addr + 8) % 640], led);
        if (unwritten !== 0) begin
            errors = errors + 1;
            $display("FAIL: 还有 %0d 个地址没写过（应为 0）", unwritten);
        end
        if (dut.u_ram.mem[dut.start_addr] !== 8'h80) begin
            errors = errors + 1;
            $display("FAIL: 窗口第 0 个样点应=触发字 0x80，实际 %h", dut.u_ram.mem[dut.start_addr]);
        end else
            $display("  ok : 触发样点正好落在窗口第 0 列（橙线对得上）");
        if ((led & (led - 8'd1)) !== 8'd0) begin
            errors = errors + 1;
            $display("FAIL: LED 应为 one-hot，实际 0x%h", led);
        end

        //================ B) sw = 0x0F（非 one-hot 非 0）→ 永不触发 ================
        sw = 8'h0F;
        repeat (20) @(posedge clk);
        if (dut.tw_internal !== 8'h0F) begin
            errors = errors + 1;
            $display("FAIL: sw=0x0F 时 tw 应保持 0x0F（严格不回落），实际 0x%h", dut.tw_internal);
        end else
            $display("  ok : sw=0x0F → tw=0x0F（严格，不回落）");
        repeat (2 * 640 * 8 + 200) @(posedge clk);   // 足够跑两整圈
        if (led_captured !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: 非 one-hot 应永不捕获，captured 实际=%b", led_captured);
        end else
            $display("  ok : 非 one-hot 时 captured=0（画面一直滚写，符合严格模式）");

        //================ C) sw = 0x01（one-hot）→ 重新捕获 ================
        sw = 8'h01;
        wait (led_captured === 1'b1);
        repeat (6) @(posedge clk);
        $display("C) sw=0x01 → captured=%b window[0]=%h led=%h",
                 led_captured, dut.u_ram.mem[dut.start_addr], led);
        if (dut.u_ram.mem[dut.start_addr] !== 8'h01) begin
            errors = errors + 1;
            $display("FAIL: 窗口第 0 个样点应=0x01，实际 %h", dut.u_ram.mem[dut.start_addr]);
        end

        //================ D) STEP=1：一行必须走完 640 个样点（sidx 0..639）========
        maxsidx = 0;
        while (!(dut.pix_en && dut.pix_x == 10'd0)) @(posedge clk);   // 等到行首
        for (n = 0; n < 2800; n = n + 1) begin      // 640 像素 × 4 拍 + 余量
            @(posedge clk);
            if (dut.u_wave_ext.sidx > maxsidx) maxsidx = dut.u_wave_ext.sidx;
        end
        $display("D) 一行内 sidx 最大 = %0d（期望 639：STEP=1 时 640 个样点都画到）", maxsidx);
        if (maxsidx !== 639) begin
            errors = errors + 1;
            $display("FAIL: STEP=1 时没走完 640 个样点（sidx 只到 %0d）", maxsidx);
        end

        $display("");
        if (errors == 0) $display(">>> PASS : 0 errors");
        else             $display(">>> FAIL : %0d errors", errors);
        $finish;
    end

    initial begin
        #20000000;
        $display(">>> TIMEOUT");
        $finish;
    end

endmodule
