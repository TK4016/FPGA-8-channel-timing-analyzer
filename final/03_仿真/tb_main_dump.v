`timescale 1ns / 1ps
//=====================================================================
// tb_main_dump —— 把主设计（top，含真 BRAM + 游标 + 触发线）一帧 dump 成 CSV
//---------------------------------------------------------------------
// 用途：确认"冒烟版看到的波形形状"在主设计里同样成立，并且能同时看到
//       白色游标竖线、橙色触发竖线。
// 做法：DIV=4 加速，等 captured=1（已冻结）后，dump 一整帧。
// 输出：main_dump.csv  enable,x,y,rgb
//=====================================================================
module tb_main_dump();

    reg        clk = 1'b0;
    reg        rst_n = 1'b0;
    reg  [7:0] sw = 8'h04;          // 触发字 one-hot（0x04 = 通道 2）
    reg        key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0;

    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    wire       led_capturing, led_captured, led_hold;

    always #5 clk = ~clk;

    top #(.DIV(4), .KEY_DEBOUNCE_CNT(10)) u_top (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    wire [11:0] rgb = {vga_r, vga_g, vga_b};

    // rgb 比 pix_x/pix_y 晚 2 拍（rd_addr 1 拍 + BRAM 1 拍）
    reg [9:0] px1 = 10'd0, px2 = 10'd0, py1 = 10'd0, py2 = 10'd0;
    always @(posedge clk) begin
        if (u_top.pix_en) begin
            px1 <= u_top.pix_x;  py1 <= u_top.pix_y;
            px2 <= px1;          py2 <= py1;
        end
    end

    integer fd, skip;

    initial begin
        fd = $fopen("main_dump.csv", "w");
        #100 rst_n = 1'b1;
        // 等捕获完成（DIV=4 下约 25.6us）
        wait (led_captured === 1'b1);
        $display("captured at %0t ns, start_addr=%0d trig_px=%0d cursor_x=%0d",
                 $time, u_top.start_addr, u_top.trig_px, u_top.cursor_x);
        // 丢掉当前这一帧，从下一帧首开始 dump 一整帧
        skip = 1;
        @(posedge clk);
        while (!(u_top.pix_en && u_top.pix_x == 10'd0 && u_top.pix_y == 10'd0))
            @(posedge clk);
        skip = 0;
        repeat (1_800_000) @(posedge clk);   // 一帧 ≈ 1.68M 拍
        $fclose(fd);
        $display("dump done");
        $finish;
    end

    always @(posedge clk) begin
        if (!skip && u_top.pix_en)
            $fdisplay(fd, "%0d,%0d,%0d,%0d", u_top.disp_en, px2, py2, rgb);
    end

endmodule
