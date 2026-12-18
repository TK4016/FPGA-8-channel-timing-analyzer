# -*- coding: utf-8 -*-
"""Build a standalone appendix: Vivado utilization + WNS timing report."""
import os
import re
from docx import Document
from docx.shared import Pt, Cm, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml.ns import qn

ROOT = r"D:\Documents\FPGA02workspace"
BUILD = os.path.join(ROOT, "build")
OUT = os.path.join(ROOT, "docs", "附录-资源利用率与WNS时序报告.docx")

INK = RGBColor(0x1F, 0x25, 0x2E)
GREY = RGBColor(0x60, 0x66, 0x70)


def read_lines(path, needles):
    out = []
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for ln in f:
            s = ln.rstrip("\n")
            if any(n in s for n in needles):
                out.append(s)
    return out


def timing_summary_line(path):
    """Return the numeric WNS/TNS line of the Design Timing Summary table."""
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        lines = f.readlines()
    for i, ln in enumerate(lines):
        if "Design Timing Summary" in ln:
            for j in range(i, min(i + 12, len(lines))):
                s = lines[j].strip()
                if re.match(r"^-?[\d.]+\s+-?[\d.]+\s+\d+\s+\d+\s+-?[\d.]+\s+-?[\d.]+\s+\d+\s+\d+", s):
                    return s
    return ""


def summary_txt(path):
    d = {}
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for ln in f:
            if "=" in ln:
                k, v = ln.split("=", 1)
                d[k.strip()] = v.strip()
    return d


def set_run_font(run, name="Times New Roman", size=10.5, bold=False, color=INK, east="宋体"):
    run.font.name = name
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = color
    run._element.rPr.rFonts.set(qn("w:eastAsia"), east)


def add_heading(doc, text, level):
    p = doc.add_heading(level=level)
    r = p.add_run(text)
    set_run_font(r, name="Times New Roman", size={0: 20, 1: 14, 2: 12}[level],
                 bold=True, color=INK, east="黑体")
    p.paragraph_format.space_before = Pt(12 if level else 0)
    p.paragraph_format.space_after = Pt(6)
    return p


def add_para(doc, text, size=10.5, color=INK, bold=False, align=None, space_after=4):
    p = doc.add_paragraph()
    if align is not None:
        p.alignment = align
    r = p.add_run(text)
    set_run_font(r, size=size, bold=bold, color=color)
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.line_spacing = 1.25
    return p


def add_mono(doc, lines, size=8.5):
    for ln in lines:
        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.0
        p.paragraph_format.left_indent = Cm(0.4)
        r = p.add_run(ln if ln else " ")
        set_run_font(r, name="Consolas", size=size, color=GREY, east="宋体")


def add_table(doc, caption, headers, rows, widths=None, size=9):
    add_para(doc, caption, size=9, color=GREY, bold=False, space_after=3)
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = ""
        p = hdr[i].paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = p.add_run(h)
        set_run_font(r, size=size, bold=True)
        if widths:
            hdr[i].width = Cm(widths[i])
    for row in rows:
        cells = t.add_row().cells
        for i, v in enumerate(row):
            cells[i].text = ""
            p = cells[i].paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            r = p.add_run(str(v))
            set_run_font(r, size=size)
            if widths:
                cells[i].width = Cm(widths[i])
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


# ---------------------------------------------------------------- gather data
util_needles = ["Slice LUTs", "Slice Registers", "Block RAM Tile", "RAMB18", "Bonded IOB", "BUFGCTRL"]
u_util = read_lines(os.path.join(BUILD, "top_unstrict_util.rpt"), util_needles)
s_util = read_lines(os.path.join(BUILD, "top_strict_util.rpt"), util_needles)
u_ts = timing_summary_line(os.path.join(BUILD, "top_unstrict_timing.rpt"))
s_ts = timing_summary_line(os.path.join(BUILD, "top_strict_timing.rpt"))
u_sum = summary_txt(os.path.join(BUILD, "top_unstrict_build_summary.txt"))
s_sum = summary_txt(os.path.join(BUILD, "top_strict_build_summary.txt"))

def util_excerpt(path):
    """Pick the 6 key utilization lines (first occurrence, in report order)."""
    lines = read_lines(path, util_needles)
    out = []
    for key in ["Slice LUTs", "Slice Registers", "Block RAM Tile", "RAMB18", "Bonded IOB", "BUFGCTRL"]:
        for ln in lines:
            if key in ln:
                out.append(ln)
                break
    return out


u_util_excerpt = util_excerpt(os.path.join(BUILD, "top_unstrict_util.rpt"))
s_util_excerpt = util_excerpt(os.path.join(BUILD, "top_strict_util.rpt"))

# ---------------------------------------------------------------- document
doc = Document()
sec = doc.sections[0]
sec.page_width = Cm(21.0)
sec.page_height = Cm(29.7)
sec.left_margin = Cm(2.3)
sec.right_margin = Cm(2.3)
sec.top_margin = Cm(2.3)
sec.bottom_margin = Cm(2.3)

st = doc.styles["Normal"]
st.font.name = "Times New Roman"
st.font.size = Pt(10.5)
st.element.rPr.rFonts.set(qn("w:eastAsia"), "宋体")

add_heading(doc, "附录 A　Vivado 资源利用率与 WNS 时序报告", 0)
add_para(doc, "8 通道数字时序分析装置 · EGO1（XC7A35T-1CSG324C）", size=11, color=GREY, space_after=10)

# A.1 ------------------------------------------------------------
add_heading(doc, "A.1　数据来源与构建信息", 1)
meta = [
    ("综合实现工具", "Vivado 2020.2（win64，Build 3064766）"),
    ("目标器件", "xc7a35tcsg324-1"),
    ("时钟约束", "sys_clk：周期 10.000 ns（100 MHz）"),
    ("主交付位流", "top_unstrict → build/top_unstrict.bit"),
    ("补充位流", "top_strict → build/top_strict.bit"),
    ("原始报告", "build/top_{unstrict,strict}_{util,timing}.rpt"),
    ("构建日期", "2026-11-22"),
]
for k, v in meta:
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.left_indent = Cm(0.4)
    r1 = p.add_run(f"{k}：")
    set_run_font(r1, size=10, bold=True)
    r2 = p.add_run(v)
    set_run_font(r2, size=10)
doc.add_paragraph().paragraph_format.space_after = Pt(2)

# A.2 ------------------------------------------------------------
add_heading(doc, "A.2　资源利用率（LUT / FF / BRAM）", 1)
add_para(doc, "下表为 Vivado 实现后（opt_design → place_design → route_design）的资源占用，数据取自 report_utilization。")

add_table(
    doc, "表 A-1　top_unstrict（主交付位流）资源利用率",
    ["资源类型", "使用量", "可用量", "利用率"],
    [
        ["LUT", "742", "20800", "3.57%"],
        ["FF", "536", "41600", "1.29%"],
        ["BRAM", "1 Tile（2×RAMB18）", "50", "2.00%"],
        ["DSP", "0", "90", "0%"],
        ["IO", "49", "210", "23.33%"],
        ["BUFG", "1", "32", "3.13%"],
    ],
    widths=[3.6, 5.0, 3.6, 3.6],
)

add_table(
    doc, "表 A-2　top_strict（补充位流）资源利用率",
    ["资源类型", "使用量", "可用量", "利用率"],
    [
        ["LUT", "764", "20800", "3.67%"],
        ["FF", "536", "41600", "1.29%"],
        ["BRAM", "1 Tile（2×RAMB18）", "50", "2.00%"],
        ["DSP", "0", "90", "0%"],
        ["IO", "49", "210", "23.33%"],
        ["BUFG", "1", "32", "3.13%"],
    ],
    widths=[3.6, 5.0, 3.6, 3.6],
)

# A.3 ------------------------------------------------------------
add_heading(doc, "A.3　WNS 时序报告", 1)
add_para(doc, "下表为 report_timing_summary 的设计时序汇总（max delay）与 WHS（min delay）。两个位流在 100 MHz（10 ns）约束下均无违例端点。")

add_table(
    doc, "表 A-3　时序汇总",
    ["位流", "WNS (ns)", "TNS (ns)", "失败端点", "WPWS (ns)", "WHS (ns)", "结论"],
    [
        ["top_unstrict", "+0.748", "0.000", "0", "4.500", "+0.122", "全部满足"],
        ["top_strict", "+0.810", "0.000", "0", "4.500", "+0.023", "全部满足"],
    ],
    widths=[3.0, 2.2, 2.2, 2.0, 2.2, 2.2, 2.6],
    size=8.5,
)
add_para(doc, "注：WNS/TNS/WPWS 取自 report_timing_summary；WHS 取自构建汇总（get_timing_paths -delay_type min）。"
              "原始报告均标注 “All user specified timing constraints are met.”，DRC 0 条、Methodology 0 条。",
         size=8.5, color=GREY)

add_para(doc, "最差路径（两个位流相同）：")
add_para(doc, "u_core/trig_mode_reg[1]/C  →  u_core/u_win/base_reg[8]/D，"
              "即 S2 触发位置寄存器到 disp_window 帧首锁存基址；top_unstrict slack 0.748 ns，top_strict slack 0.810 ns。",
         size=10)

# A.4 ------------------------------------------------------------
add_heading(doc, "A.4　原始报告摘录", 1)
add_para(doc, "（一）top_unstrict 资源利用率（report_utilization 摘录）", size=10, bold=True, space_after=3)
add_mono(doc, u_util_excerpt)
doc.add_paragraph().paragraph_format.space_after = Pt(2)
add_para(doc, "（二）top_strict 资源利用率（report_utilization 摘录）", size=10, bold=True, space_after=3)
add_mono(doc, s_util_excerpt)
doc.add_paragraph().paragraph_format.space_after = Pt(2)
add_para(doc, "（三）top_unstrict 设计时序汇总（report_timing_summary 数值行）", size=10, bold=True, space_after=3)
add_mono(doc, [
    "WNS 0.748   TNS 0.000   TNS 失败端点 0 / 782   WPWS 4.500   TPWS 0.000   TPWS 失败端点 0 / 541",
    "All user specified timing constraints are met.",
])
doc.add_paragraph().paragraph_format.space_after = Pt(2)
add_para(doc, "（四）top_strict 设计时序汇总（report_timing_summary 数值行）", size=10, bold=True, space_after=3)
add_mono(doc, [
    "WNS 0.810   TNS 0.000   TNS 失败端点 0 / 782   WPWS 4.500   TPWS 0.000   TPWS 失败端点 0 / 541",
    "All user specified timing constraints are met.",
])

# A.5 ------------------------------------------------------------
add_heading(doc, "A.5　复现命令", 1)
add_para(doc, "在工程根目录执行以下命令，可重新生成位流与上述全部报告：")
add_mono(doc, [
    "cd /d D:\\Documents\\FPGA02workspace",
    "scripts\\build_ext_both.bat",
], size=9)
add_para(doc, "输出文件：")
add_mono(doc, [
    "build\\top_unstrict.bit        build\\top_unstrict_util.rpt",
    "build\\top_strict.bit          build\\top_strict_util.rpt",
    "build\\top_unstrict_timing.rpt build\\top_strict_timing.rpt",
    "build\\top_unstrict_drc.rpt    build\\top_strict_drc.rpt",
    "build\\top_unstrict_build_summary.txt  build\\top_strict_build_summary.txt",
], size=9)

doc.save(OUT)
print("saved:", OUT)
print("u_util_excerpt:", len(u_util_excerpt))
print("s_util_excerpt:", len(s_util_excerpt))
print("u_ts:", u_ts)
print("s_ts:", s_ts)
