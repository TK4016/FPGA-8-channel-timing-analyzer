# -*- coding: utf-8 -*-
"""Build 图 3-3: three-panel VGA timing figure.
(a) pix_en every 4 clk (210-360 ns)
(b) hsync first low at 26.24 us (10-80 us)
(c) vsync first low at 15.68 ms (15.4-16.8 ms)
"""
from PIL import Image, ImageDraw

f_a = r"D:\Documents\FPGA02workspace\docs\fig\vga2_pixen.png"
f_b = r"D:\Documents\FPGA02workspace\docs\fig\vga3_hsync.png"
f_c = r"D:\Documents\FPGA02workspace\docs\fig\vga1_vsync.png"
out = r"D:\Documents\FPGA02workspace\docs\fig\3-3-VGA时序仿真-组合.png"

ims = [Image.open(p).convert("RGB") for p in (f_a, f_b, f_c)]
for i, im in enumerate(ims):
    print(i, im.size)
W = max(im.width for im in ims)
GAP = 10
H = sum(im.height for im in ims) + GAP * (len(ims) - 1)
canvas = Image.new("RGB", (W, H), (255, 255, 255))
y = 0
for idx, im in enumerate(ims):
    canvas.paste(im, ((W - im.width) // 2, y))
    y += im.height
    if idx < len(ims) - 1:
        ImageDraw.Draw(canvas).line([(0, y + GAP // 2), (W, y + GAP // 2)],
                                    fill=(200, 205, 212), width=1)
        y += GAP
canvas.save(out, "PNG")
print("saved:", out, canvas.size)
