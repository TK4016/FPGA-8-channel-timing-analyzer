# -*- coding: utf-8 -*-
from docx import Document

out = []

def show(name, text):
    out.append("\n" + "=" * 70)
    out.append("FILE: " + name)
    out.append("=" * 70)
    out.append(text)

docx_path = r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-10\数字FPGA类-2-20261001-104102.docx"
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
    r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-11\top_acq.v",
    r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-10\top_shift_ram(1).v",
    r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-10\tb_top_shift_ram(1).v",
    r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-11\top_shift_ram.xdc",
    r"D:\programfiles\Vivado\projects\FPGA_02\FPGA_02.srcs\sources_1\new\top_shift_ram.v",
    r"D:\programfiles\Vivado\projects\FPGA_02\FPGA_02.srcs\sources_1\new\vga_timing.v",
    r"D:\programfiles\Vivado\projects\FPGA_02\FPGA_02.srcs\sources_1\new\cdc_latch.v",
    r"D:\programfiles\Vivado\projects\FPGA_02\FPGA_02.srcs\sim_1\new\tb_vga_timing.v",
    r"D:\programfiles\Vivado\projects\FPGA_02\FPGA_02.srcs\sim_1\new\tb_cdc_latch.v",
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

with open(r"D:\Documents\FPGA02workspace\decoded_output.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print("done, wrote", len(out), "lines")
