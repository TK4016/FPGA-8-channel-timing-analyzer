`timescale 1ns / 1ps
//=====================================================================
// text_overlay —— 在 VGA 底部空白区叠加一行文字
//---------------------------------------------------------------------
// 显示内容（26 个字符，每字符 16x16 点阵）：
//     TW=xx Fs=100kHz T=-123us
//   xx     = trigger_word 的两位十六进制（大写）
//   100    = fs_khz（100 / 50 / 20，其他值显示 " --"）
//   T=-123 = 游标相对触发点的时间（us 整数，正数显示空格、负数显示 '-'）
//   t4..t0 = 5 位 BCD（最高位在前），neg = 1 表示负
//
// 位置：X0=8, Y0=464，占 416x16 像素。
//   CH7 的低电平线在 y=7*60+42=462，463~479 是空白区，正好放文字。
//
// 用法（顶层）：
//   wire text_on; wire [11:0] text_color;
//   text_overlay u_text(
//       .pixel_x(pix_x), .pixel_y(pix_y),
//       .trigger_word(sw), .fs_khz(16'd100),
//       .text_on(text_on), .text_color(text_color));
//   assign vga_r = text_on ? text_color[11:8] : rgb[11:8];  // g/b 同理
//
// 优先级：文字最高（盖住游标/触发线）。因为文字在空白区，实际不会打架。
//=====================================================================
module text_overlay #(
    parameter X0    = 8,      // 左上角 x
    parameter Y0    = 464,    // 左上角 y
    parameter NCHAR = 26      // 字符数
)(
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [7:0]  trigger_word,
    input  wire [15:0] fs_khz,
    input  wire        neg,    // 游标时间符号：1 = 负
    input  wire [3:0]  t4,     // 时间 BCD 最高位
    input  wire [3:0]  t3,
    input  wire [3:0]  t2,
    input  wire [3:0]  t1,
    input  wire [3:0]  t0,     // 时间 BCD 最低位
    output wire        text_on,
    output wire [11:0] text_color
);

    // ---- 相对坐标 ----
    wire [9:0] lx = pixel_x - X0[9:0];
    wire [9:0] ly = pixel_y - Y0[9:0];
    wire in_area = (pixel_x >= X0[9:0]) && (pixel_x < X0[9:0] + NCHAR * 16) &&
                   (pixel_y >= Y0[9:0]) && (pixel_y < Y0[9:0] + 16);

    wire [4:0] ci  = lx[8:4];   // 第几个字符（lx / 16，26 字符需要 5 位）
    wire [3:0] col = lx[3:0];   // 字符内第几列
    wire [3:0] row = ly[3:0];   // 字符内第几行

    // ---- 触发字两位十六进制 ----
    wire [3:0] hi = trigger_word[7:4];
    wire [3:0] lo = trigger_word[3:0];
    wire [7:0] ch_hi = (hi < 4'd10) ? (8'h30 + {4'd0, hi}) : (8'h41 + {4'd0, hi} - 8'd10);
    wire [7:0] ch_lo = (lo < 4'd10) ? (8'h30 + {4'd0, lo}) : (8'h41 + {4'd0, lo} - 8'd10);

    // ---- 采样率三位数字（100 / 50 / 20）----
    reg [7:0] d_h, d_t, d_o;
    always @(*) begin
        case (fs_khz)
            16'd100: begin d_h = 8'h31; d_t = 8'h30; d_o = 8'h30; end  // "100"
            16'd50:  begin d_h = 8'h20; d_t = 8'h35; d_o = 8'h30; end  // " 50"
            16'd20:  begin d_h = 8'h20; d_t = 8'h32; d_o = 8'h30; end  // " 20"
            default: begin d_h = 8'h20; d_t = 8'h2D; d_o = 8'h2D; end  // " --"
        endcase
    end

    // ---- 字符序列：T W = H L space F s = d d d k H z + time ----
    // 前导零消隐：最高位为 0 时显示空格，个位永远显示
    wire lz4 = (t4 == 4'd0);
    wire lz3 = lz4 && (t3 == 4'd0);
    wire lz2 = lz3 && (t2 == 4'd0);
    wire lz1 = lz2 && (t1 == 4'd0);

    reg [7:0] ch;
    always @(*) begin
        case (ci)
            5'd0:  ch = 8'h54;   // T
            5'd1:  ch = 8'h57;   // W
            5'd2:  ch = 8'h3D;   // =
            5'd3:  ch = ch_hi;
            5'd4:  ch = ch_lo;
            5'd5:  ch = 8'h20;   // space
            5'd6:  ch = 8'h46;   // F
            5'd7:  ch = 8'h73;   // s
            5'd8:  ch = 8'h3D;   // =
            5'd9:  ch = d_h;
            5'd10: ch = d_t;
            5'd11: ch = d_o;
            5'd12: ch = 8'h6B;   // k
            5'd13: ch = 8'h48;   // H
            5'd14: ch = 8'h7A;   // z
            5'd15: ch = 8'h20;   // space
            5'd16: ch = 8'h54;   // T
            5'd17: ch = 8'h3D;   // =
            5'd18: ch = neg ? 8'h2D : 8'h20;  // '-' 或空格
            5'd19: ch = lz4 ? 8'h20 : (8'h30 + {4'd0, t4});
            5'd20: ch = lz3 ? 8'h20 : (8'h30 + {4'd0, t3});
            5'd21: ch = lz2 ? 8'h20 : (8'h30 + {4'd0, t2});
            5'd22: ch = lz1 ? 8'h20 : (8'h30 + {4'd0, t1});
            5'd23: ch = 8'h30 + {4'd0, t0};
            5'd24: ch = 8'h75;   // u
            5'd25: ch = 8'h73;   // s
            default: ch = 8'h20;
        endcase
    end

    // ---- 字库 ----
    wire [15:0] glyph;
    font_rom u_font (
        .code (ch),
        .row  (row),
        .bits (glyph)
    );

    assign text_on    = in_area && glyph[15 - col];
    assign text_color = 12'hFF0;   // 黄色

endmodule
