`timescale 1ns / 1ps
//=====================================================================
// text_overlay_freq —— 在 VGA 底部叠加一行 39 字符文字（含测频）
//---------------------------------------------------------------------
// 内容：TW=xx Fs=100kHz T= 12345us Fin2=22500Hz
//   前 26 字符与 text_overlay 完全一致；
//   后 13 字符 " Fin<ch>=xxxxxHz" 是所选通道频率（ch=0..7，use_ext=0 时全部空格）。
//
// 位置：X0=8, Y0=464，39*16 = 624 像素，x 8..631，正好落在 640 宽内。
// 字库：font_rom_freq（在 font_rom 基础上补了 'i' 'n' '.'）
//=====================================================================
module text_overlay_freq #(
    parameter X0    = 8,
    parameter Y0    = 464,
    parameter NCHAR = 39
)(
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [7:0]  trigger_word,
    input  wire [15:0] fs_khz,
    input  wire        neg,
    input  wire [3:0]  t4,
    input  wire [3:0]  t3,
    input  wire [3:0]  t2,
    input  wire [3:0]  t1,
    input  wire [3:0]  t0,
    input  wire [19:0] fin_bcd,
    input  wire [2:0]  freq_sel,   // 当前测频通道（显示为 Fin<ch>=）
    input  wire        use_ext,
    output wire        text_on,
    output wire [11:0] text_color
);

    localparam ENDX = X0 + NCHAR * 16;

    // ---- 相对坐标 ----
    wire [9:0] lx = pixel_x - X0[9:0];
    wire [9:0] ly = pixel_y - Y0[9:0];
    wire in_area = (pixel_x >= X0[9:0]) && (pixel_x < ENDX[9:0]) &&
                   (pixel_y >= Y0[9:0]) && (pixel_y < Y0[9:0] + 16);

    wire [5:0] ci  = lx[9:4];   // 第几个字符 0..38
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

    // ---- 游标时间 BCD 前导零消隐 ----
    wire lz4 = (t4 == 4'd0);
    wire lz3 = lz4 && (t3 == 4'd0);
    wire lz2 = lz3 && (t2 == 4'd0);
    wire lz1 = lz2 && (t1 == 4'd0);

    // ---- 频率 BCD 前导零消隐 ----
    wire [3:0] f4 = fin_bcd[19:16];
    wire [3:0] f3 = fin_bcd[15:12];
    wire [3:0] f2 = fin_bcd[11:8];
    wire [3:0] f1 = fin_bcd[7:4];
    wire [3:0] f0 = fin_bcd[3:0];
    wire fl4 = (f4 == 4'd0);
    wire fl3 = fl4 && (f3 == 4'd0);
    wire fl2 = fl3 && (f2 == 4'd0);
    wire fl1 = fl2 && (f1 == 4'd0);

    wire [7:0] SP = 8'h20;

    reg [7:0] ch;
    always @(*) begin
        case (ci)
            6'd0:  ch = 8'h54;   // T
            6'd1:  ch = 8'h57;   // W
            6'd2:  ch = 8'h3D;   // =
            6'd3:  ch = ch_hi;
            6'd4:  ch = ch_lo;
            6'd5:  ch = 8'h20;   // space
            6'd6:  ch = 8'h46;   // F
            6'd7:  ch = 8'h73;   // s
            6'd8:  ch = 8'h3D;   // =
            6'd9:  ch = d_h;
            6'd10: ch = d_t;
            6'd11: ch = d_o;
            6'd12: ch = 8'h6B;   // k
            6'd13: ch = 8'h48;   // H
            6'd14: ch = 8'h7A;   // z
            6'd15: ch = 8'h20;   // space
            6'd16: ch = 8'h54;   // T
            6'd17: ch = 8'h3D;   // =
            6'd18: ch = neg ? 8'h2D : 8'h20;
            6'd19: ch = lz4 ? 8'h20 : (8'h30 + {4'd0, t4});
            6'd20: ch = lz3 ? 8'h20 : (8'h30 + {4'd0, t3});
            6'd21: ch = lz2 ? 8'h20 : (8'h30 + {4'd0, t2});
            6'd22: ch = lz1 ? 8'h20 : (8'h30 + {4'd0, t1});
            6'd23: ch = 8'h30 + {4'd0, t0};
            6'd24: ch = 8'h75;   // u
            6'd25: ch = 8'h73;   // s
            6'd26: ch = 8'h20;   // space
            6'd27: ch = use_ext ? 8'h46 : SP;                 // F
            6'd28: ch = use_ext ? 8'h69 : SP;                 // i
            6'd29: ch = use_ext ? 8'h6E : SP;                 // n
            6'd30: ch = use_ext ? (8'h30 + {5'd0, freq_sel}) : SP;  // 通道号 0..7
            6'd31: ch = use_ext ? 8'h3D : SP;                 // =
            6'd32: ch = !use_ext ? SP : (fl4 ? SP : (8'h30 + {4'd0, f4}));
            6'd33: ch = !use_ext ? SP : (fl3 ? SP : (8'h30 + {4'd0, f3}));
            6'd34: ch = !use_ext ? SP : (fl2 ? SP : (8'h30 + {4'd0, f2}));
            6'd35: ch = !use_ext ? SP : (fl1 ? SP : (8'h30 + {4'd0, f1}));
            6'd36: ch = !use_ext ? SP : (8'h30 + {4'd0, f0});
            6'd37: ch = use_ext ? 8'h48 : SP;                 // H
            6'd38: ch = use_ext ? 8'h7A : SP;                 // z
            default: ch = 8'h20;
        endcase
    end

    // ---- 字库 ----
    wire [15:0] glyph;
    font_rom_freq u_font (
        .code (ch),
        .row  (row),
        .bits (glyph)
    );

    assign text_on    = in_area && glyph[15 - col];
    assign text_color = 12'hFF0;   // 黄色

endmodule
