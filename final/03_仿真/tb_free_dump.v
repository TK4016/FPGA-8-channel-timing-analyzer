`timescale 1ns / 1ps
//=====================================================================
// tb_free_dump —— 观察主线在"触发字不是 one-hot（拨码=0）"时画面长什么样
//---------------------------------------------------------------------
// 目的：验证"主线没触发 → 一直自由滚写"是不是用户看到的"和之前一样"。
// sw = 0（非 one-hot）→ trigger_compare 永不命中 → captured 恒 0 →
// RAM 一直在被 100kHz 覆盖，显示读的是滚动的混合数据。
// 跑 50us 后 dump 一帧。
//=====================================================================
module tb_free_dump();

    reg clk = 1'b0, rst_n = 1'b0;
    reg [7:0] sw = 8'h00;   // 非 one-hot → 永不触发
    reg key_mode = 1'b0, key_left = 1'b0, key_right = 1'b0;
    wire vga_hs, vga_vs, led_capturing, led_captured, led_hold;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [7:0] led;
    always #5 clk = ~clk;

    top #(.DIV(4), .KEY_DEBOUNCE_CNT(10), .KEY_REPEAT_DELAY(40), .KEY_REPEAT_INTERVAL(10)) u_top (
        .clk(clk), .rst_n(rst_n), .sw(sw),
        .key_mode(key_mode), .key_left(key_left), .key_right(key_right),
        .vga_hs(vga_hs), .vga_vs(vga_vs),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
        .led(led), .led_capturing(led_capturing),
        .led_captured(led_captured), .led_hold(led_hold)
    );

    wire [11:0] rgb = {vga_r, vga_g, vga_b};
    reg [9:0] px1=10'd0, px2=10'd0, py1=10'd0, py2=10'd0;
    always @(posedge clk) if (u_top.pix_en) begin
        px1 <= u_top.pix_x; py1 <= u_top.pix_y;
        px2 <= px1;         py2 <= py1;
    end

    integer fd;
    initial begin
        fd = $fopen("free_dump.csv", "w");
        #100 rst_n = 1'b1;
        repeat (5_000) @(posedge clk);   // 50us：free-run 滚了很多轮
        $display("captured=%b capturing=%b hold=%b (sw=0 应保持 0 采集不冻结)",
                 led_captured, led_capturing, led_hold);
        repeat (1_800_000) @(posedge clk);
        $fclose(fd);
        $finish;
    end
    always @(posedge clk)
        if (rst_n && u_top.pix_en)
            $fdisplay(fd, "%0d,%0d,%0d,%0d", u_top.disp_en, px2, py2, rgb);

endmodule
