# -*- coding: utf-8 -*-
"""Replace 图 3-4 (cursor sim waveform) with the new combined figure and fix caption."""
from docx import Document
from docx.oxml.ns import qn

SRC = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版2.docx"
DST = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版3.docx"
IMG = r"D:\Documents\FPGA02workspace\docs\fig\3-4-游标控制仿真-组合.png"
W, H = 1899, 728

doc = Document(SRC)

# locate caption
cap_idx = None
for i, p in enumerate(doc.paragraphs):
    if p.text.strip().startswith("图 3-4"):
        cap_idx = i
        break
assert cap_idx is not None, "图 3-4 caption not found"
print("caption paragraph:", cap_idx, "->", doc.paragraphs[cap_idx].text.strip()[:40])

img_idx = cap_idx - 1
inl = None
for pi in range(img_idx, max(-1, img_idx - 3), -1):
    found = doc.paragraphs[pi]._element.findall('.//' + qn('wp:inline'))
    if found:
        inl = found[0]
        img_idx = pi
        break
assert inl is not None, "图 3-4 image not found"
print("image paragraph:", img_idx)

blip = inl.find('.//' + qn('a:blip'))
rid = blip.get(qn('r:embed'))
part = doc.part.related_parts[rid]
print("old part:", part.partname, len(part.blob), "bytes")

with open(IMG, "rb") as f:
    new_bytes = f.read()
part._blob = new_bytes
print("new blob:", len(new_bytes), "bytes")

# keep width, recompute height to preserve aspect ratio
old_ext = inl.find(qn('wp:extent'))
cx = int(old_ext.get('cx'))
cy = int(round(cx * H / W))
for e in [old_ext] + inl.findall('.//' + qn('a:ext')):
    if e is not None:
        e.set('cx', str(cx))
        e.set('cy', str(cy))
print("extent ->", cx, cy)

# update caption, preserving first-run formatting
cap = doc.paragraphs[cap_idx]
new_cap = ("图 3-4 游标控制模块仿真波形（tb_cursor）："
           "(a) 左移链——光标减到 0 后保持，left_rep 每 0.5 µs 继续发、left_step 仍有效，"
           "cursor_x 恒为 000，再给 left_pulse 也不下溢；"
           "(b) 右移链——左边界收尾 4→0、保持 0，右边界从 0 起步按 0.5 µs/步扫描。")
runs = cap.runs
if runs:
    runs[0].text = new_cap
    for r in runs[1:]:
        r.text = ""
else:
    cap.add_run(new_cap)
print("caption updated")

doc.save(DST)
print("saved:", DST)

# verify
d2 = Document(DST)
print("\n=== verify ===")
c = None
for i, p in enumerate(d2.paragraphs):
    if p.text.strip().startswith("图 3-4"):
        c = i
        break
print("caption:", d2.paragraphs[c].text.strip()[:80], "...")
inl2 = d2.paragraphs[c - 1]._element.findall('.//' + qn('wp:inline'))[0]
blip2 = inl2.find('.//' + qn('a:blip'))
p2 = d2.part.related_parts[blip2.get(qn('r:embed'))]
print("image bytes:", len(p2.blob), " (expect", len(new_bytes), ")")
e2 = inl2.find(qn('wp:extent'))
print("extent:", e2.get('cx'), e2.get('cy'))
