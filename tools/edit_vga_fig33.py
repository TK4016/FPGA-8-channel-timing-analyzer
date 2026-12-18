# -*- coding: utf-8 -*-
"""图 3-3: replace VGA timing figure with the 3-panel composite and update text/caption."""
from docx import Document
from docx.oxml.ns import qn

DOC = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版2.docx"
IMG = r"D:\Documents\FPGA02workspace\docs\fig\3-3-VGA时序仿真-组合.png"
W, H = 1885, 870

doc = Document(DOC)

# --- locate image paragraph 93 and caption 94
inl = None
for pi in range(90, 100):
    found = doc.paragraphs[pi]._element.findall('.//' + qn('wp:inline'))
    if found and pi < 96:
        # pick the one whose next non-empty paragraph starts with 图 3-3
        for j in range(pi + 1, pi + 4):
            if doc.paragraphs[j].text.strip().startswith("图 3-3"):
                inl = found[0]
                img_idx = pi
                break
    if inl is not None:
        break
assert inl is not None, "图 3-3 image not found"
print("image paragraph:", img_idx)

cap_idx = None
for i, p in enumerate(doc.paragraphs):
    if p.text.strip().startswith("图 3-3"):
        cap_idx = i
        break
assert cap_idx is not None
print("caption paragraph:", cap_idx)

# --- replace image bytes
blip = inl.find('.//' + qn('a:blip'))
rid = blip.get(qn('r:embed'))
part = doc.part.related_parts[rid]
print("old:", part.partname, len(part.blob), "bytes")
with open(IMG, "rb") as f:
    new_bytes = f.read()
part._blob = new_bytes
print("new:", len(new_bytes), "bytes")

# --- extent (keep width, recompute height)
old_ext = inl.find(qn('wp:extent'))
cx = int(old_ext.get('cx'))
cy = int(round(cx * H / W))
for e in [old_ext] + inl.findall('.//' + qn('a:ext')):
    if e is not None:
        e.set('cx', str(cx))
        e.set('cy', str(cy))
print("extent:", cx, cy)

# --- rewrite 3.4 body paragraph (index 91)
body = doc.paragraphs[91]
new_body = ("VGA 时序采用标准 640×480@60 兼容参数：像素节拍 25 MHz（100 MHz 经 4 分频使能，"
            "pix_en 每 4 拍高 1 拍、每像素 40 ns），一行 800 像素（32 µs），一帧 525 行（16.8 ms），"
            "行频 31.25 kHz、场频 59.52 Hz。计数器 hcnt/vcnt 以可视区左上角为 0 点，因此同步不在 0 时刻："
            "水平方向 0～639 为可视区、640～655 为前肩、656～751 为行同步（低有效 96 像素）、752～799 为后肩；"
            "垂直方向 0～479 为可视区、480～489 为前肩、490～491 为场同步（低有效 2 行）、492～524 为后肩。"
            "仿真中 hsync 的第一个低电平出现在 656×40 ns = 26.24 µs，"
            "vsync 的第一个低电平出现在 490×32 µs = 15.68 ms，同步脉宽与前后肩均与标准 640×480@60 一致。"
            "pix_en 只作使能（高 1 拍），不生成新时钟，避免引入跨时钟域；VGA 时序仿真波形如图 3-3 所示。")
rs = body.runs
if rs:
    rs[0].text = new_body
    for r in rs[1:]:
        r.text = ""
else:
    body.add_run(new_body)

# --- caption
cap = doc.paragraphs[cap_idx]
new_cap = ("图 3-3 VGA 时序控制器仿真波形（tb_wave_render）："
           "(a) pix_en 每 4 拍高 1 拍，pix_x 每 40 ns 加 1；"
           "(b) 行同步——pix_y 每 32 µs 加 1，hsync 首个低电平在 26.24 µs；"
           "(c) 场同步——pix_y=490 时 vsync 拉低，首个低电平在 15.68 ms。")
rs = cap.runs
if rs:
    rs[0].text = new_cap
    for r in rs[1:]:
        r.text = ""
else:
    cap.add_run(new_cap)

import os
TMP = DOC + ".tmp.docx"
doc.save(TMP)
print("saved temp:", TMP)

# verify the temp copy
d2 = Document(TMP)
print("\n=== verify (temp) ===")
print("body[91]:", d2.paragraphs[91].text.strip()[:70], "...")
print("cap:", d2.paragraphs[cap_idx].text.strip()[:80], "...")
inl2 = d2.paragraphs[img_idx]._element.findall('.//' + qn('wp:inline'))[0]
p2 = d2.part.related_parts[inl2.find('.//' + qn('a:blip')).get(qn('r:embed'))]
print("image bytes:", len(p2.blob), "(expect", len(new_bytes), ")")
e2 = inl2.find(qn('wp:extent'))
print("extent:", e2.get('cx'), e2.get('cy'),
      "ratio", round(int(e2.get('cx')) / int(e2.get('cy')), 4),
      "img ratio", round(W / H, 4))
print("paragraphs:", len(d2.paragraphs), "images:", len(d2.inline_shapes))

try:
    os.replace(TMP, DOC)
    print("\n[OK] replaced original:", DOC)
except PermissionError as e:
    print("\n[LOCKED] original still open (Word); temp kept at:", TMP)
    print("  ->", e)

