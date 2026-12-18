# -*- coding: utf-8 -*-
"""
make_display_mockups.py -- 生成 VGA 显示界面的 3 张效果草图（纯 Pillow）

输出到 docs/fig/display_drafts/：
  display_now.png          现状：黑底 8 色方波 + 触发橙线 + 游标白线 + 底部文字
  display_option_instrument.png  方向B 仪器化：暗色网格 + 通道标签 + 顶部状态栏 + 触发/游标标记
  display_option_minimal.png     方向C 极简：换配色与线条，不加信息

用法：python tools\make_display_mockups.py
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "docs", "fig", "display_drafts"))
os.makedirs(OUT, exist_ok=True)

S = 2
W, H = 640, 480
MONO = r"C:\Windows\Fonts\consola.ttf"

PAL_NOW = [(0, 240, 0), (0, 240, 240), (240, 240, 0), (240, 0, 240),
           (240, 60, 60), (60, 100, 255), (0, 200, 200), (150, 150, 150)]
PAL_INST = [(90, 224, 130), (80, 214, 214), (232, 210, 90), (216, 120, 216),
            (238, 116, 116), (126, 164, 255), (96, 208, 208), (172, 172, 172)]
PAL_MIN = [(96, 206, 182), (76, 194, 224), (116, 214, 152), (86, 186, 206),
           (104, 210, 194), (96, 200, 214), (124, 210, 172), (142, 172, 182)]


def font(size, mono=True):
    return ImageFont.truetype(MONO, int(size * S))


def gen_bits(nsamp):
    periods = [2, 3, 4, 6, 8, 12, 18, 28]
    return [[1 if (s // (p // 2)) % 2 == 0 else 0 for s in range(nsamp)] for p in periods]


def draw_trace(d, bits, px_samp, x0, y0, hi_off, lo_off, color, lw=2):
    hi = y0 + hi_off
    lo = y0 + lo_off
    ns = len(bits)
    i = 0
    while i < ns:
        b = bits[i]
        j = i
        while j < ns and bits[j] == b:
            j += 1
        xa = x0 + i * px_samp
        xb = x0 + j * px_samp
        yy = hi if b else lo
        d.line([xa * S, yy * S, xb * S, yy * S], fill=color, width=lw * S)
        if i > 0:
            d.line([xa * S, hi * S, xa * S, lo * S], fill=color, width=lw * S)
        i = j


def save(img, name):
    p = os.path.join(OUT, name)
    img.save(p, "PNG")
    print("wrote", p)


def mock_now():
    img = Image.new("RGB", (W * S, H * S), (8, 8, 12))
    d = ImageDraw.Draw(img)
    ns = 80
    px_samp = W // ns
    bits = gen_bits(ns)
    row_h = (H - 16) // 8  # 底部留 16px 文字带
    for ch in range(8):
        y0 = ch * row_h
        draw_trace(d, bits[ch], px_samp, 0, y0, 10, 36, PAL_NOW[ch])
    # 触发橙线（中）+ 游标白线
    d.line([320 * S, 0, 320 * S, (H - 16) * S], fill=(255, 136, 0), width=2 * S)
    d.line([520 * S, 0, 520 * S, (H - 16) * S], fill=(255, 255, 255), width=2 * S)
    d.text((8 * S, (H - 13) * S), "TW=0x04  Fs=100kHz", font=font(9), fill=(240, 200, 40))
    save(img, "display_now.png")


def mock_instrument():
    img = Image.new("RGB", (W * S, H * S), (10, 12, 18))
    d = ImageDraw.Draw(img)
    TOP = 18  # 顶部状态栏高度
    # 顶部状态栏
    d.rectangle([0, 0, W * S, TOP * S], fill=(20, 24, 34))
    d.text((6 * S, 3 * S), "Fs=100kHz  TW=0x04  Fin=22.5kHz  T=1.234ms",
           font=font(9), fill=(140, 220, 140))
    # 网格
    for gx in range(80, W, 80):
        d.line([gx * S, TOP * S, gx * S, H * S], fill=(26, 30, 42), width=1 * S)
    row_h = (H - TOP) // 8
    ns = 80
    px_samp = W // ns
    bits = gen_bits(ns)
    GUT = 26  # 左侧通道标签栏宽
    for ch in range(8):
        y0 = TOP + ch * row_h
        # 通道分隔线
        d.line([GUT * S, y0 * S, W * S, y0 * S], fill=(24, 28, 40), width=1 * S)
        # 通道标签
        lab = "CH%d" % ch
        d.text((2 * S, (y0 + row_h // 2) * S), lab, font=font(8),
               fill=PAL_INST[ch], anchor="lm")
        draw_trace(d, bits[ch], px_samp, GUT, y0, 9, 34, PAL_INST[ch])
    # 触发橙线 + 顶部三角标记
    tx = 320
    d.line([tx * S, TOP * S, tx * S, H * S], fill=(255, 150, 20), width=2 * S)
    d.polygon([(tx * S, TOP * S), (tx * S - 5 * S, (TOP + 7) * S),
               (tx * S + 5 * S, (TOP + 7) * S)], fill=(255, 150, 20))
    # 游标白线 + 顶部读数
    cx = 520
    d.line([cx * S, TOP * S, cx * S, H * S], fill=(255, 255, 255), width=1 * S)
    d.text(((cx + 4) * S, (TOP + 2) * S), "s=65", font=font(8), fill=(230, 230, 230))
    save(img, "display_option_instrument.png")


def mock_minimal():
    img = Image.new("RGB", (W * S, H * S), (16, 18, 22))
    d = ImageDraw.Draw(img)
    ns = 80
    px_samp = W // ns
    bits = gen_bits(ns)
    row_h = H // 8
    for ch in range(8):
        y0 = ch * row_h
        # 极淡的通道分隔线
        d.line([0, y0 * S, W * S, y0 * S], fill=(24, 26, 32), width=1 * S)
        draw_trace(d, bits[ch], px_samp, 0, y0, 12, 38, PAL_MIN[ch], lw=3)
    # 触发 + 游标用细线，弱化存在感
    d.line([320 * S, 0, 320 * S, H * S], fill=(240, 170, 70), width=1 * S)
    d.line([520 * S, 0, 520 * S, H * S], fill=(200, 200, 210), width=1 * S)
    save(img, "display_option_minimal.png")


if __name__ == "__main__":
    mock_now()
    mock_instrument()
    mock_minimal()
    print("done")
