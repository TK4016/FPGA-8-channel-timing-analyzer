# -*- coding: utf-8 -*-
from docx import Document

out = []

def show(name, text):
    out.append("\n" + "=" * 70)
    out.append("FILE: " + name)
    out.append("=" * 70)
    out.append(text)

docx_path = "<外部输入>/数字FPGA类-2-题目.docx"
doc = Document(docx_path)
lines = []
for p in doc.paragraphs:
    if p.text.strip():
        lines.append(p.text)
for i, t in enumerate(doc.tables):
    lines.append(f"[表格 {i+1}]")
    for row in t.rows:
        cells = [c.text.strip() for c in row.cells]
        lines.append(" | ".join(cells))
show("docx 题目", "\n".join(lines))

gbk_files = [
    "<外部输入>/top_acq.v",
    "<外部输入>/top_shift_ram.v",
    "<外部输入>/tb_top_shift_ram.v",
    "<外部输入>/top_shift_ram.xdc",
    "<本地 Vivado 工程>/top_shift_ram.v",
    "<本地 Vivado 工程>/vga_timing.v",
    "<本地 Vivado 工程>/cdc_latch.v",
    "<本地 Vivado 工程>/tb_vga_timing.v",
    "<本地 Vivado 工程>/tb_cdc_latch.v",
]
for f in gbk_files:
    raw = open(f, "rb").read()
    text = None
    for enc in ("gbk", "gb18030", "utf-8"):
        try:
            text = raw.decode(enc)
            used = enc
            break
        except Exception:
            continue
    if text is None:
        text = raw.decode("utf-8", errors="replace")
        used = "utf-8(replace)"
    show(f + f"  [{used}]", text)

with open("decoded_output.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print("done, wrote", len(out), "lines")
