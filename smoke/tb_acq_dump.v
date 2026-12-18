`timescale 1ns / 1ps
//=====================================================================
// tb_acq_dump —— 采集完成后 dump 640 个样点 + 记录每次写的地址，
// 定位"哪个地址从来没被写"以及它相对触发点的位置。
//=====================================================================
module tb_acq_dump();

    reg clk = 0, rst_n = 0;

    wire [9:0] start_addr, trig_px, wr_addr;
    wire [7:0] cur_data, rd_data_render, sig_out;
    wire hold, capturing, captured;

    top_shift_ram #(.DIV(4)) u_dut (
        .clk(clk), .rst_n(rst_n),
        .trigger_word(8'h80),
        .restart(1'b0),
        .cursor_x(10'd0),
        .mode_pulse(1'b0),
        .rd_addr_render(10'd0),
        .start_addr(start_addr), .trig_px(trig_px),
        .cur_data(cur_data), .rd_data_render(rd_data_render),
        .hold(hold), .sig_out(sig_out), .wr_addr(wr_addr),
        .capturing(capturing), .captured(captured)
    );

    always #5 clk = ~clk;

    // 记录写序列
    reg [9:0] wlog [0:800];
    integer wc = 0;
    always @(posedge clk) begin
        if (u_dut.u_ram.wr_en && wc < 800) begin
            wlog[wc] = u_dut.u_ram.wr_addr;
            wc = wc + 1;
        end
    end

    // 记录 captured 上升沿时的信息
    reg cap_d = 0;
    always @(posedge clk) begin
        cap_d <= captured;
        if (captured && !cap_d)
            $display("captured rising: wr_addr=%0d (写完最后一个) ", wr_addr);
    end

    // 触发点附近逐拍日志
    integer t = 0;
    always @(posedge clk) begin
        t = t + 1;
        if (t < 45)
            $display("  t=%0d sig=%b trig=%b wr_en=%b wr_addr=%0d state=%0d csamp=%0d",
                     t, u_dut.sig_out, u_dut.trig_pulse, u_dut.u_ram.wr_en,
                     u_dut.u_ram.wr_addr, u_dut.u_ctrl.state, u_dut.u_ctrl.sample_cnt);
    end

    integer i, bad;
    reg [7:0] v;
    integer ones;
    reg written [0:639];

    initial begin
        #100 rst_n = 1;
        #60000;

        $display("captured=%b wr_addr=%0d start_addr=%0d trig_px=%0d  total_writes=%0d",
                 captured, wr_addr, start_addr, trig_px, wc);

        // 哪些地址被写过
        for (i = 0; i < 640; i = i + 1) written[i] = 0;
        for (i = 0; i < wc && i < 800; i = i + 1) written[wlog[i]] = 1;

        bad = 0;
        for (i = 0; i < 640; i = i + 1)
            if (!written[i]) begin
                $display("  NEVER WRITTEN addr = %0d  (mem=%b)", i, u_dut.u_ram.mem[i]);
                bad = bad + 1;
            end
        $display("never-written count = %0d", bad);

        // 写序列头尾
        $display("first writes : %0d %0d %0d %0d %0d", wlog[0], wlog[1], wlog[2], wlog[3], wlog[4]);
        $display("last  writes : %0d %0d %0d %0d %0d",
                 wlog[wc-5], wlog[wc-4], wlog[wc-3], wlog[wc-2], wlog[wc-1]);

        // 窗口附近
        $display("--- window (start_addr .. +17) ---");
        for (i = 0; i < 18; i = i + 1)
            $display("  win[%0d] addr %0d = %b", i, (start_addr + i) % 640,
                     u_dut.u_ram.mem[(start_addr + i) % 640]);

        if (bad == 0) $display(">>> PASS : 640 个地址全写过");
        else          $display(">>> FAIL : %0d 个地址从未写", bad);
        $finish;
    end

endmodule
