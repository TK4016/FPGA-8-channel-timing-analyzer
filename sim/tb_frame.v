`timescale 1ns / 1ps
//=====================================================================
// tb_frame —— 抓一帧 VGA 画面 dump 成文本，供 Python 重建 PNG
// 目的：给"游标时间读数"新功能做一张真实仿真的渲染帧截图。
// 注意：本 tb 只用于生成截图，不属于交付的 7 个 tb。
//=====================================================================
module tb_frame;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg         rst_n = 1'b0;
    reg  [7:0]  sw = 8'h04;        // 触发字 0x04（one-hot，能触发）
    reg         key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0;
    reg         key_src = 1'b0, key_clk = 1'b0;
    reg         dip_cont = 1'b0;
    reg  [7:0]  ext_in = 8'h00;

    wire        vga_hs, vga_vs;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire [7:0]  led;
    wire        led_capturing, led_captured, led_hold;

    top_ext_core #(
        .TRIG_STRICT        (1'b0),
        .ZERO_TO_80         (1'b1),
        .USE_EXT_DEFAULT    (1'b0),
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

    integer fd;
    integer cnt;
    initial begin
        fd = $fopen("frame_dump.txt", "w");
        if (fd == 0) begin $display("FAIL: cannot open dump file"); $finish; end

        rst_n = 1'b0;
        repeat (20) @(posedge clk);
        rst_n = 1'b1;

        // 等捕获完成（26us 量级），再对齐到下一帧首
        repeat (200000) @(posedge clk);   // 2ms
        @(posedge dut.frame_start);

        $display("TIME CHECK: cursor_x=%0d cursor_samp=%0d offset=%0d neg=%b t_us=%0d bcd=%0d",
                 dut.cursor_x, dut.cursor_samp, dut.offset,
                 dut.neg_r, dut.t_us_r, dut.bcd_r);

        // 抓一帧（800x525 个像素节拍）
        cnt = 0;
        while (cnt < 800 * 525) begin
            @(posedge clk);
            if (dut.pix_en) begin
                if (dut.disp_en)
                    $fwrite(fd, "%0d %0d %0d\n", dut.pix_x, dut.pix_y, dut.rgb_final);
                cnt = cnt + 1;
            end
        end
        $fclose(fd);
        $display(">>> dumped one frame");
        $finish;
    end

endmodule
