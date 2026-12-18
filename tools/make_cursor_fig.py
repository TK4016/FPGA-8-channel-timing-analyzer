# -*- coding: utf-8 -*-
"""Build the 3-panel cursor simulation figure for 图 3-4.

(a) short press / debounce   (100-900 ns)
(b) left-move chain, left boundary hold   (60-68 us)
(c) right-move chain, boundary tail + right scan   (58-74 us)
"""
from PIL import Image, ImageDraw

f2 = r"D:\Documents\FPGA02workspace\docs\fig\游标控制仿真-短按.png"
f3 = r"D:\Documents\FPGA02workspace\docs\fig\3-4-游标控制仿真-左边界.png"
f1 = r"D:\Documents\FPGA02workspace\docs\fig\游标控制仿真-边界与右扫.png"
out = r"D:\Documents\FPGA02workspace\docs\fig\3-4-游标控制仿真-组合.png"

a = Image.open(f2).convert("RGB")   # short press, no toolbar
b = Image.open(f3).convert("RGB")   # left chain
c = Image.open(f1).convert("RGB")   # right chain, has title bar + toolbar
c = c.crop((0, 72, c.width, c.height))

# strip any thin window border on a (keep it simple: just use as-is)
print("a:", a.size, "b:", b.size, "c:", c.size)

W = max(a.width, b.width, c.width)
GAP = 10
H = a.height + b.height + c.height + 2 * GAP
canvas = Image.new("RGB", (W, H), (255, 255, 255))
y = 0
for im in (a, b, c):
    canvas.paste(im, (0, y))
    y += im.height
    if im is not c:
        d = ImageDraw.Draw(canvas)
        d.line([(0, y + GAP // 2), (W, y + GAP // 2)], fill=(200, 205, 212), width=1)
        y += GAP

canvas.save(out, "PNG")
print("saved:", out, canvas.size)
