# -*- coding: utf-8 -*-
"""
gen_font_freq.py -- 生成 src/font_rom_freq.v

在现有 src/font_rom.v 的基础上，补 'i' 'n' '.' 三个字形（供 "Fin=22500Hz" 显示），
输出独立模块 font_rom_freq，原 font_rom.v 不改动。

用法：python tools/gen_font_freq.py
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "src", "font_rom.v"))
OUT = os.path.normpath(os.path.join(HERE, "..", "src", "font_rom_freq.v"))

W, H = 16, 16
base_font = ImageFont.load_default()


def glyph(ch):
    """与 gen_font.py 相同：8x8 点阵字体画，再 2 倍最近邻放大到 16x16。"""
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


def case_block(ch):
    code = ord(ch)
    rows = glyph(ch)
    block = []
    block.append("            8'h%02X: begin  // '%s'" % (code, ch))
    block.append("                case (row)")
    for i, r in enumerate(rows):
        block.append("                    4'd%-2d: bits = 16'h%04X;" % (i, r))
    block.append("                    default: bits = 16'h0000;")
    block.append("                endcase")
    block.append("            end")
    return block


def main():
    with open(SRC, "r", encoding="utf-8") as f:
        text = f.read()

    text = text.replace("module font_rom (", "module font_rom_freq (")
    text = text.replace("// font_rom.v --", "// font_rom_freq.v --")
    text = text.replace("// 字符集：0-9 A-F 空格 T W F s k H z =",
                        "// 字符集：原 font_rom 字形 + 'i' 'n' '.'")

    marker = "            default: bits = 16'h0000;\n        endcase"
    if marker not in text:
        raise SystemExit("marker not found in font_rom.v")

    extra = []
    for ch in "in.":
        extra += case_block(ch)
    text = text.replace(marker, "\n".join(extra) + "\n" + marker, 1)

    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
