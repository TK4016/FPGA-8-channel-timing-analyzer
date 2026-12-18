# -*- coding: utf-8 -*-
"""
gen_font.py -- 生成 8x16 点阵字符 ROM（Verilog），供 VGA 文字叠加使用

用法：python tools\gen_font.py
输出：src_extra/font_rom.v

字符集：0-9 A-F 空格 T W F s k H z =
坐标系：每个字符 8 列 x 16 行，bit7 = 最左像素
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "src_extra", "font_rom.v"))
os.makedirs(os.path.dirname(OUT), exist_ok=True)

FONT = r"C:\Windows\Fonts\consola.ttf"
CHARS = "0123456789ABCDEF TWFskHz="

W, H = 16, 16
base_font = ImageFont.load_default()


def glyph(ch):
    """先按 8x8 画（Pillow 自带点阵字体），再 2 倍最近邻放大到 16x16。"""
    small = Image.new("L", (8, 8), 0)
    d = ImageDraw.Draw(small)
    if ch != " ":
        d.text((1, -2), ch, font=base_font, fill=255)
    img = small.resize((W, H), Image.NEAREST)
    rows = []
    for y in range(H):
        bits = 0
        for x in range(W):
            if img.getpixel((x, y)) > 90:
                bits |= 1 << (15 - x)
        rows.append(bits)
    return rows


def ascii_art(rows):
    for r in rows:
        print("".join("#" if (r >> (15 - x)) & 1 else "." for x in range(16)))


def main():
    lines = []
    lines.append("//=====================================================================")
    lines.append("// font_rom.v -- 16x16 点阵字库（由 tools/gen_font.py 自动生成，勿手改）")
    lines.append("// 字符集：0-9 A-F 空格 T W F s k H z =")
    lines.append("// 用法：font_lookup(ASCII码, 行号0~15) -> 16 位点阵，bit15 = 最左像素")
    lines.append("//=====================================================================")
    lines.append("`timescale 1ns / 1ps")
    lines.append("module font_rom (")
    lines.append("    input  wire [7:0] code,   // ASCII")
    lines.append("    input  wire [3:0] row,    // 0~15")
    lines.append("    output reg  [15:0] bits   // bit15 = 最左")
    lines.append(");")
    lines.append("    always @(*) begin")
    lines.append("        case (code)")
    for ch in CHARS:
        code = ord(ch)
        rows = glyph(ch)
        lines.append("            8'h%02X: begin  // '%s'" % (code, ch if ch != " " else "space"))
        lines.append("                case (row)")
        for i, r in enumerate(rows):
            lines.append("                    4'd%-2d: bits = 16'h%04X;" % (i, r))
        lines.append("                    default: bits = 16'h0000;")
        lines.append("                endcase")
        lines.append("            end")
    lines.append("            default: bits = 16'h0000;")
    lines.append("        endcase")
    lines.append("    end")
    lines.append("endmodule")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT, len(lines), "lines")

    # 抽几个字符在终端预览
    for ch in "0ATWkz=":
        print("---", ch)
        ascii_art(glyph(ch))


if __name__ == "__main__":
    main()
