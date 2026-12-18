# -*- coding: utf-8 -*-
"""Fix: the 3.6 block was inserted before the TOC line '四、...' instead of the
real Heading-1 '四、引脚约束与资源利用'. Move it, and bump the remaining TOC pages."""
import os
from docx import Document
from docx.oxml.ns import qn

DOC = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版2.docx"
doc = Document(DOC)

bad = []
for p in doc.paragraphs:
    t = p.text.strip()
    if p.style.name.startswith("Heading") and t == "3.6 发挥部分实现":
        bad.append(p._element)
    elif (t.startswith("本节对应赛题“发挥部分”")
          or t.startswith("（1）2 个移位循环周期回放")
          or t.startswith("（2）20/50/100 kHz")
          or t.startswith("（3）VGA 文字信息")
          or t.startswith("（4）单次/连续采集")):
        bad.append(p._element)
print("misplaced paragraphs:", len(bad))
assert len(bad) == 6, "expected 6"

for el in bad:
    el.getparent().remove(el)

real = None
for p in doc.paragraphs:
    if p.style.name == "Heading 1" and p.text.strip().startswith("四、"):
        real = p
        break
assert real is not None, "real 四、 heading not found"
print("real heading:", real.text.strip())

for el in bad:
    real._element.addprevious(el)

# bump remaining TOC page numbers (5.2 .. 6.2)
bumped = []
for p in doc.paragraphs:
    t = p.text
    if "\t" not in t:
        continue
    head, page = t.rsplit("\t", 1)
    if head.strip().startswith(("5.2", "5.3", "5.4", "六、", "6.1", "6.2")) and page.strip().isdigit():
        ts = p._element.findall('.//' + qn('w:t'))
        ts[-1].text = str(int(page) + 1)
        bumped.append((head.strip(), page, ts[-1].text))
print("bumped:", bumped)

TMP = DOC + ".tmp.docx"
doc.save(TMP)
try:
    os.replace(TMP, DOC)
    print("[OK] replaced")
except PermissionError as e:
    print("[LOCKED] temp kept:", TMP, e)
