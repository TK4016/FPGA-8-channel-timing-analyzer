`timescale 1ns / 1ps
module wave_ram #(
    parameter DEPTH = 640,
    parameter AW    = 10          // 地址位宽；1280 深度时用 11
)(
    input  wire          clk,
    input  wire          rst_n,
    input  wire          wr_en,
    input  wire [7:0]    wr_data,
    output reg  [AW-1:0] wr_addr,
    input  wire [AW-1:0] rd_addr,
    output reg  [7:0]    rd_data,
    input  wire [AW-1:0] rd_addr2,
    output reg  [7:0]    rd_data2
);

    // 强制 BRAM 推断；1W2R 会被 Vivado 自动复制成 2 个 BRAM18（写入同时灌给两个）
    // 默认 DEPTH=640 保持旧的 top/top_shift_ram 不变；top_ext_core 用 DEPTH=1280/AW=11。
    (* ram_style = "block" *)
    reg [7:0] mem [0:DEPTH-1];

    // 写地址递增
    // 【为什么用同步复位】原来这里是 `posedge clk or negedge rst_n`（异步复位），
    //   而 wr_addr 直接驱动 RAMB18 的地址脚 ADDRARDADDR。Vivado 的 DRC 会因此报
    //   20 条 REQP-1840：复位有效期间地址脚可能乱跳、把存储内容写坏，而且静态时序
    //   分析不覆盖复位路径。改成同步复位后地址只会在时钟沿上动，这条告警就消失了。
    //   功能上没有变化：复位期间 wr_en 不写。默认 640 深时第一次捕获会写满整圈；
    //   预触发版（1280 深）捕获只写 640 点，正好保留另外 640 点触发前历史。
    // 单独 always 块
    always @(posedge clk) begin
        if (!rst_n)
            wr_addr <= {AW{1'b0}};
        else if (wr_en) begin
            if (wr_addr == DEPTH - 1)
                wr_addr <= {AW{1'b0}};
            else
                wr_addr <= wr_addr + 1'b1;
        end
    end

    // mem 写操作--纯同步、无复位，单独 always 块（BRAM 推断的关键）
    always @(posedge clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;
    end

    // 读口 1：同步读（VGA 渲染用）
    always @(posedge clk) begin
        rd_data <= mem[rd_addr];
    end

    // 读口 2：同步读（游标用）
    always @(posedge clk) begin
        rd_data2 <= mem[rd_addr2];
    end

endmodule