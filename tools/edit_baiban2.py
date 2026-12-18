# -*- coding: utf-8 -*-
"""In-place: put the 3-panel cursor figure into 排版版2 and fix the caption."""
from docx import Document
from docx.oxml.ns import qn

DOC = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版2.docx"
IMG = r"D:\Documents\FPGA02workspace\docs\fig\3-4-游标控制仿真-组合.png"
W, H = 1900, 1011

doc = Document(DOC)

cap_idx = None
for i, p in enumerate(doc.paragraphs):
    if p.text.strip().startswith("图 3-4"):
        cap_idx = i
        break
assert cap_idx is not None, "图 3-4 caption not found"
print("caption paragraph:", cap_idx)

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

old_ext = inl.find(qn('wp:extent'))
cx = int(old_ext.get('cx'))
cy = int(round(cx * H / W))
for e in [old_ext] + inl.findall('.//' + qn('a:ext')):
    if e is not None:
        e.set('cx', str(cx))
        e.set('cy', str(cy))
print("extent ->", cx, cy)

cap = doc.paragraphs[cap_idx]
new_cap = ("图 3-4 游标控制模块仿真波形（tb_cursor）："
           "(a) 短按——right_pulse 只宽 1 拍，cursor_x 100→101→100"
           "（图中为十六进制 064→065→064）；"
           "(b) 左移链——光标减到 0 后保持，left_rep 每 0.5 µs 继续发、left_step 仍有效，"
           "再给 left_pulse 也不下溢；"
           "(c) 右移链——左边界收尾 4→0、保持 0，右边界从 0 起步按 0.5 µs/步扫描。")
runs = cap.runs
if runs:
    runs[0].text = new_cap
    for r in runs[1:]:
        r.text = ""
else:
    cap.add_run(new_cap)

doc.save(DOC)
print("saved in place:", DOC)

# verify
d2 = Document(DOC)
c = None
for i, p in enumerate(d2.paragraphs):
    if p.text.strip().startswith("图 3-4"):
        c = i
        break
print("\ncaption:", d2.paragraphs[c].text.strip()[:90], "...")
inl2 = d2.paragraphs[c - 1]._element.findall('.//' + qn('wp:inline'))[0]
p2 = d2.part.related_parts[inl2.find('.//' + qn('a:blip')).get(qn('r:embed'))]
print("image bytes:", len(p2.blob), "(expect", len(new_bytes), ")")
e2 = inl2.find(qn('wp:extent'))
print("extent:", e2.get('cx'), e2.get('cy'))
print("images total:", len(d2.inline_shapes))
