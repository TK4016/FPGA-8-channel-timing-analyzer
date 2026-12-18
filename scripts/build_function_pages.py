# -*- coding: utf-8 -*-
"""
Draft: keep the teammate's 15-page deck, apply factual updates,
and insert two new pages before the closing slide:
  - 功能展示：基础 6/6
  - 功能展示：发挥 4/4
The design-highlights page and closing-page outlook are added later.
"""
from __future__ import annotations

import copy
from pathlib import Path

from lxml import etree
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_LINE_DASH_STYLE
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.opc.constants import RELATIONSHIP_TYPE as RT
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

SRC = Path(r"D:\Documents\FPGA02workspace\output\8通道数字时序分析装置-决赛答辩-含连续采集.pptx")
OUT = Path(r"D:\Documents\FPGA02workspace\output\8通道数字时序分析装置-决赛答辩-去AI味版-v2.pptx")

GREEN = "00551F"
GREEN2 = "3E7C4F"
DARK = "1F2B23"
GRAY = "6B7A6E"
LIGHT_GREEN = "EAF4EC"
BORDER = "D6E3D8"
AMBER = "B7791F"
BASELINE = "9AA79D"


def find_shape(slide, name):
    for sh in slide.shapes:
        if sh.name == name:
            return sh
    raise KeyError(name)


def set_shape_text(shape, text):
    tf = shape.text_frame
    p = tf.paragraphs[0]
    if p.runs:
        p.runs[0].text = text
        for r in p.runs[1:]:
            r._r.getparent().remove(r._r)
    else:
        r = p.add_run()
        r.text = text
    for para in list(tf.paragraphs[1:]):
        para._p.getparent().remove(para._p)


def set_run_font(run, font="微软雅黑", size=12, bold=False, color=DARK):
    run.font.name = font
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = RGBColor.from_string(color)
    rPr = run._r.get_or_add_rPr()
    ea = rPr.find(qn("a:ea"))
    if ea is None:
        ea = rPr.makeelement(qn("a:ea"), {})
        rPr.append(ea)
    ea.set("typeface", "微软雅黑")


def add_text(slide, x, y, w, h, text, size=12, bold=False, color=DARK,
             font="微软雅黑", line_spacing=1.12, align=PP_ALIGN.LEFT,
             anchor=MSO_ANCHOR.TOP):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    tf.margin_bottom = 0
    tf.vertical_anchor = anchor
    p = tf.paragraphs[0]
    p.alignment = align
    p.line_spacing = line_spacing
    p.space_after = Pt(0)
    r = p.add_run()
    r.text = text
    set_run_font(r, font=font, size=size, bold=bold, color=color)
    return tb


def add_rect(slide, x, y, w, h, fill, line=None, line_w=0.75, dash=None):
    sh = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y),
                                Inches(w), Inches(h))
    sh.fill.solid()
    sh.fill.fore_color.rgb = RGBColor.from_string(fill)
    if line:
        sh.line.color.rgb = RGBColor.from_string(line)
        sh.line.width = Pt(line_w)
        if dash is not None:
            sh.line.dash_style = dash
    else:
        sh.line.fill.background()
    sh.text_frame.text = ""
    return sh


def duplicate_slide(prs, src_index):
    src = prs.slides[src_index]
    dest = prs.slides.add_slide(src.slide_layout)

    for sh in list(dest.shapes):
        sh._element.getparent().remove(sh._element)

    rel_map = {}
    for rid, rel in src.part.rels.items():
        if rel.reltype == RT.SLIDE_LAYOUT:
            continue
        if rel.is_external:
            new_rid = dest.part.relate_to(rel.target_ref, rel.reltype, is_external=True)
        else:
            new_rid = dest.part.relate_to(rel.target_part, rel.reltype)
        rel_map[rid] = new_rid

    def remap_rids(el):
        for node in el.iter():
            for attr, val in list(node.attrib.items()):
                if val in rel_map and attr.startswith(
                    "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}"
                ):
                    node.set(attr, rel_map[val])

    src_csld = src._element.cSld
    src_bg = src_csld.find(qn("p:bg"))
    dest_csld = dest._element.cSld
    dest_bg = dest_csld.find(qn("p:bg"))
    if dest_bg is not None:
        dest_csld.remove(dest_bg)
    if src_bg is not None:
        new_bg = copy.deepcopy(src_bg)
        remap_rids(new_bg)
        dest_csld.insert(0, new_bg)

    for sh in src.shapes:
        el = copy.deepcopy(sh._element)
        remap_rids(el)
        dest.shapes._spTree.append(el)

    return dest


def set_cell_border(cell, top=None, bottom=None, left=None, right=None):
    tcPr = cell._tc.get_or_add_tcPr()
    for tag in ("a:lnL", "a:lnR", "a:lnT", "a:lnB"):
        for el in tcPr.findall(qn(tag)):
            tcPr.remove(el)

    def make(tag, spec):
        ln = etree.Element(qn(tag))
        if spec is None:
            etree.SubElement(ln, qn("a:noFill"))
        else:
            w, color = spec
            ln.set("w", str(w))
            sf = etree.SubElement(ln, qn("a:solidFill"))
            c = etree.SubElement(sf, qn("a:srgbClr"))
            c.set("val", color)
        return ln

    for i, (tag, spec) in enumerate(
        [("a:lnL", left), ("a:lnR", right), ("a:lnT", top), ("a:lnB", bottom)]
    ):
        tcPr.insert(i, make(tag, spec))


def style_cell(cell, text, size=10.5, bold=False, color=DARK, align=PP_ALIGN.LEFT,
               font="微软雅黑", top=None, bottom=None):
    cell.fill.background()
    cell.vertical_anchor = MSO_ANCHOR.MIDDLE
    cell.margin_left = Inches(0.07)
    cell.margin_right = Inches(0.05)
    cell.margin_top = Inches(0.02)
    cell.margin_bottom = Inches(0.02)
    set_cell_border(cell, top=top, bottom=bottom, left=None, right=None)
    tf = cell.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.alignment = align
    p.line_spacing = 1.0
    p.space_after = Pt(0)
    if p.runs:
        r = p.runs[0]
        r.text = text
        for extra in p.runs[1:]:
            extra._r.getparent().remove(extra._r)
    else:
        r = p.add_run()
        r.text = text
    set_run_font(r, font=font, size=size, bold=bold, color=color)


def _normalize_run(run):
    name = run.font.name
    if name not in ("MiSans", "JetBrains Mono"):
        return
    new_name = "微软雅黑" if name == "MiSans" else "Consolas"
    run.font.name = new_name
    rPr = run._r.get_or_add_rPr()
    ea = rPr.find(qn("a:ea"))
    if ea is None:
        ea = rPr.makeelement(qn("a:ea"), {})
        rPr.append(ea)
    ea.set("typeface", "微软雅黑" if new_name == "微软雅黑" else "Consolas")


def normalize_fonts(prs):
    """Replace fonts that are commonly missing on the venue PC.
    Keeps the original look but avoids glyph fallback (e.g. LED -> garbage).
    """
    for slide in prs.slides:
        for sh in slide.shapes:
            if sh.has_text_frame:
                for p in sh.text_frame.paragraphs:
                    for r in p.runs:
                        _normalize_run(r)
            if sh.has_table:
                for row in sh.table.rows:
                    for cell in row.cells:
                        for p in cell.text_frame.paragraphs:
                            for r in p.runs:
                                _normalize_run(r)


def build_table(slide, x, y, w, h, rows, col_widths, row_heights,
                header_size=11, body_size=10.5):
    nrows = len(rows)
    ncols = len(rows[0])
    table_shape = slide.shapes.add_table(nrows, ncols, Inches(x), Inches(y),
                                         Inches(w), Inches(h))
    table = table_shape.table
    # remove the built-in table style (we style every cell explicitly)
    tblPr = table._tbl.tblPr
    for child in list(tblPr):
        tblPr.remove(child)
    for ci, cw in enumerate(col_widths):
        table.columns[ci].width = Inches(cw)
    for ri, rh in enumerate(row_heights):
        table.rows[ri].height = Inches(rh)

    for ri, row in enumerate(rows):
        for ci, (text, align, color, bold, size) in enumerate(row):
            cell = table.cell(ri, ci)
            top = (19050, GREEN) if ri == 0 else (6350, BORDER)
            bottom = (12700, GREEN) if ri == 0 else (9525, BORDER)
            style_cell(cell, text, size=size, bold=bold, color=color,
                       align=align, top=top, bottom=bottom)
    return table_shape


# --------------------------------------------------------------------------
# load the teammate's 15-page deck
# --------------------------------------------------------------------------
prs = Presentation(str(SRC))

# de-slop: remove the redundant "实测 7.1 Hz" pill on the continuous page
_cont = prs.slides[10]
_pill_text = None
for _sh in _cont.shapes:
    if _sh.has_text_frame and _sh.text_frame.text.strip() == "实测 7.1 Hz":
        _pill_text = _sh
        break
if _pill_text is not None:
    for _sh in list(_cont.shapes):
        if (_sh.left == _pill_text.left and _sh.top == _pill_text.top
                and _sh.width == _pill_text.width and _sh.height == _pill_text.height):
            _sh._element.getparent().remove(_sh._element)

# factual updates in the teammate pages (structure / wording otherwise unchanged)
for sh in prs.slides[2].shapes:
    if sh.has_table:
        cell = sh.table.rows[7].cells[1]
        cell.text_frame.paragraphs[0].runs[0].text = "单次：板级已验证；连续：20 kHz 档板级验证通过"

set_shape_text(
    find_shape(prs.slides[4], "m3-body"),
    "IDLE → CAPTURE → DONE；DONE 锁定画面。单次/连续均已板级验证，连续在 20 kHz 档自动重触发。",
)
set_shape_text(find_shape(prs.slides[4], "a3-t"), "U3 = 1 自动重触发")

set_shape_text(
    find_shape(prs.slides[7], "lead"),
    "全部测量交互由 4 枚按键与拨码完成：S3 / S0 移动游标，S2 切换触发位置，S4 切换采样率，U3 选择单次或连续。",
)
set_shape_text(
    find_shape(prs.slides[7], "m3-body"),
    "LD0~LD7 显示游标处 8 通道电平；D15/D14/D13 = captured / capturing / hold。",
)

status = find_shape(prs.slides[8], "status-text")
p0, p1 = status.text_frame.paragraphs[0], status.text_frame.paragraphs[1]
p0.runs[0].text = "单次采集："
p0.runs[1].text = "已完成板级验证"
p1.runs[0].text = "连续采集："
p1.runs[1].text = "板级验证通过"

# slide 10: internal source + rate gear wording (internal source is same-clock, shape does not change)
set_shape_text(
    find_shape(prs.slides[9], "body"),
    "内置走马灯 one-hot 自测源验证全链路；S4 三档切换，OSD 显示 Fs（内置源同源，波形形状不变；外部固定频率才显疏密）；改拨码自动重捕。",
)

# slide 11: external mid/right pre-trigger limitation (avoid overclaim)
set_shape_text(
    find_shape(prs.slides[11], "m2-body"),
    "Fs=100 kHz 下 640 样点满屏、频率阶梯完整；触发位置三档切换正常；外部中/右预触发有回绕限制，演示用左触发。",
)

# slide 14: use the final live bit top_strict resource numbers
res = find_shape(prs.slides[14], "res-table")
res.table.cell(1, 1).text_frame.paragraphs[0].runs[0].text = "764"
res.table.cell(1, 2).text_frame.paragraphs[0].runs[0].text = "3.7 %（共 20800）"
set_shape_text(find_shape(prs.slides[14], "n1-val"), "+0.810 ns")
set_shape_text(find_shape(prs.slides[14], "n2-val"), "+0.023 ns")
set_shape_text(
    find_shape(prs.slides[14], "foot"),
    "数据引自设计报告 §5.2 资源利用、§5.3 时序分析；现场 bit：top_strict。",
)

# dates
set_shape_text(find_shape(prs.slides[0], "date"), "2026 年 12 月")
set_shape_text(find_shape(prs.slides[-1], "date"), "2026 年 12 月 · Sun Yat-Sen University")

# --------------------------------------------------------------------------
# insert two new slides before the closing slide
# --------------------------------------------------------------------------
before = len(prs.slides)
KEEP = {"title", "ul-thin", "ul-thick", "logo", "sec", "pnum"}

new1 = duplicate_slide(prs, 2)
sldIdLst = prs.slides._sldIdLst
sldId = sldIdLst[-1]
sldIdLst.remove(sldId)
sldIdLst.insert(15, sldId)  # before the original closing slide (index 15 -> 16)

new2 = duplicate_slide(prs, 2)
sldIdLst = prs.slides._sldIdLst
sldId = sldIdLst[-1]
sldIdLst.remove(sldId)
sldIdLst.insert(16, sldId)

for s in (new1, new2):
    for sh in list(s.shapes):
        if sh.name not in KEEP:
            sh._element.getparent().remove(sh._element)

assert len(prs.slides) == before + 2
assert prs.slides[15] is new1
assert prs.slides[16] is new2

# --------------------------------------------------------------------------
# new page 1: 功能展示（基础 6/6）
# --------------------------------------------------------------------------
set_shape_text(find_shape(new1, "title"), "功能展示：基础 6/6")
set_shape_text(find_shape(new1, "sec"), "附 · 功能对照")
add_text(new1, 0.60, 1.10, 12.0, 0.32,
         "全部上板验证。",
         size=11.5, color=GRAY)

basic_headers = [
    ("编号", PP_ALIGN.CENTER, GREEN, True, 11),
    ("题目要求", PP_ALIGN.LEFT, GREEN, True, 11),
    ("我们的实现（模块）", PP_ALIGN.LEFT, GREEN, True, 11),
]
basic_rows = [
    basic_headers,
    [("B1", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("内置 8 位并行移位源（100 kHz）+ 外部 8 路 J5", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("shift_gen + input_sync + S1 源选择；J5 接外部 8 路", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("B2", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("拨码预置 8 位触发字；8 路完全匹配时触发捕获，缓存一周期", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("trigger_word + trigger_compare（全等、单拍）+ capture_ctrl（640 点）", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("B3", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("VGA 自左向右显示 8 路不重叠波形，≥1 个移位周期", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("vga_timing 640×480 + wave_render 8 行不重叠；帧首锁存", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("B4", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("三种触发位置：开始跟踪 / 中心触发 / 终止跟踪", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("S2 → start_addr：内置 offset 0/8/15，外部 0/320/639", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("B5", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("可左右移动的竖线时间游标；8 个 LED 显示游标处 8 路状态", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("cursor_ctrl + wave_ram 第二读口 → LD0~LD7；长按连发", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("B6", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("按键：触发模式切换、游标左右移动、系统复位", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("key_debounce + key_repeat；S2/S3/S0/S6；S5 禁用（PROG）", PP_ALIGN.LEFT, DARK, False, 10.5)],
]
build_table(new1, 0.55, 1.52, 12.15, 4.14, basic_rows,
            [0.55, 5.00, 6.60],
            [0.42] + [0.62] * 6, header_size=11, body_size=10.5)

add_text(new1, 0.58, 5.86, 12.15, 0.22,
         "模块细节见 P5–P8。",
         size=9, color=GRAY)

new1.notes_slide.notes_text_frame.text = (
    "【功能 6/6】6 条基本要求逐条对照，每行给出实现模块。"
    "强调：全部上板，不是只仿真；具体效果现场实物展示。"
)

# --------------------------------------------------------------------------
# new page 2: 功能展示（发挥 4/4）
# --------------------------------------------------------------------------
set_shape_text(find_shape(new2, "title"), "功能展示：发挥 4/4")
set_shape_text(find_shape(new2, "sec"), "附 · 功能对照")
add_text(new2, 0.60, 1.10, 12.0, 0.32,
         "单次/连续均已上板验证。",
         size=11.5, color=GRAY)

ext_headers = [
    ("编号", PP_ALIGN.CENTER, GREEN, True, 11),
    ("题目要求", PP_ALIGN.LEFT, GREEN, True, 11),
    ("我们的实现（模块）", PP_ALIGN.LEFT, GREEN, True, 11),
]
ext_rows = [
    ext_headers,
    [("E1", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("触发捕获后存储波形，支持回放 2 个移位周期", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("STEP=40，一屏 16 点 = 2 个 8 步周期；捕获后冻结", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("E2", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("移位时钟 20/50/100 kHz 三档，按键切换", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("clk_gear + shift_gen_sel；S4 循环切换；切换同时 restart", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("E3", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("VGA 界面增加文字：当前触发字、采样时钟频率", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("text_overlay + font_rom；底部 TW=xx · Fs=xxx kHz", PP_ALIGN.LEFT, DARK, False, 10.5)],
    [("E4", PP_ALIGN.CENTER, GREEN, True, 10.5),
     ("单次 / 连续采集切换；连续模式下每次满足触发自动刷新", PP_ALIGN.LEFT, DARK, False, 10.5),
     ("auto_rearm；U3（小 DIP 最左第 1 位）；100 ms hold + 帧首 restart", PP_ALIGN.LEFT, DARK, False, 10.5)],
]
build_table(new2, 0.55, 1.52, 8.00, 4.05, ext_rows,
            [0.50, 3.20, 4.30],
            [0.45] + [0.90] * 4, header_size=11, body_size=10.5)

# right card: continuous acquisition mechanism
add_rect(new2, 8.75, 1.50, 4.05, 4.00, "FFFFFF", line=BORDER, line_w=1.0)
add_text(new2, 8.95, 1.64, 2.55, 0.26, "连续采集（E4）", size=11.5, bold=True, color=GREEN2)
add_text(new2, 11.32, 1.64, 1.28, 0.24, "top_strict", size=8.2, bold=True, color=GREEN,
         align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
add_text(new2, 8.95, 1.96, 3.65, 0.44,
         "捕获 640 点 → 保持 100 ms → 等 VGA 帧首 → auto_restart → 再捕获",
         size=9.3, color=DARK, line_spacing=1.05)
add_text(new2, 8.95, 2.42, 3.65, 0.52,
         "≈ 7.1 Hz", size=26, bold=True, color=GREEN)
add_text(new2, 8.95, 2.96, 3.65, 0.22,
         "20 kHz 档 · 一轮 ≈ 140 ms", size=9.0, color=GREEN2)
add_text(new2, 8.95, 3.22, 3.65, 0.34,
         "K3/L1 亮≈108 ms / 灭≈32 ms；M1 互补。",
         size=9.2, color=DARK)
add_text(new2, 8.95, 3.62, 3.65, 0.36,
         "不是实时滚动；100 kHz 档灭 6.4 ms，看起来像常亮；验收用 20 kHz。",
         size=8.2, color=GRAY)

# one-cycle bar: hold 100 ms -> frame wait 8.4 ms -> capture 32 ms
x0, span = 8.95, 3.65
cycle_ms, hold_ms, wait_ms = 140.4, 100.0, 8.4
x_hold = x0 + span * hold_ms / cycle_ms
x_wait = x0 + span * (hold_ms + wait_ms) / cycle_ms
add_text(new2, 8.95, 4.16, 3.65, 0.20,
         "一轮周期", size=8.2, bold=True, color=GREEN2)
add_rect(new2, x0, 4.42, x_hold - x0, 0.24, GREEN, line=None)
add_rect(new2, x_hold, 4.42, x_wait - x_hold, 0.24, "A9D2B4", line=None)
add_rect(new2, x_wait, 4.42, x0 + span - x_wait, 0.24, AMBER, line=None)
add_text(new2, x0, 4.68, 1.30, 0.20, "保持 100 ms", size=7.4, color=DARK)
add_text(new2, x_wait, 4.68, x0 + span - x_wait, 0.20, "采集 32 ms", size=7.4, color=DARK)

add_text(new2, 0.58, 5.78, 12.15, 0.22,
         "模块细节见 P5–P8；现场实物展示为准。",
         size=9, color=GRAY)

new2.notes_slide.notes_text_frame.text = (
    "【发挥 4/4】2 周期回放=STEP40；三档=S4；VGA 文字=TW/Fs；单次/连续=U3。"
    "连续 20 kHz 在 top_strict 上验：32 ms 采集、K3/L1 ≈7.1 Hz；不是实时滚动。"
)

# --------------------------------------------------------------------------
# new page 3: 设计亮点（3 个主创 + 作品丰富度）
# --------------------------------------------------------------------------
new3 = duplicate_slide(prs, 2)
sldIdLst = prs.slides._sldIdLst
sldId = sldIdLst[-1]
sldIdLst.remove(sldId)
sldIdLst.insert(17, sldId)  # before the closing slide
assert prs.slides[17] is new3
assert len(prs.slides) == before + 3

for sh in list(new3.shapes):
    if sh.name not in KEEP:
        sh._element.getparent().remove(sh._element)

set_shape_text(find_shape(new3, "title"), "系统设计与实现特色")
set_shape_text(find_shape(new3, "sec"), "附 · 系统特色")

add_text(new3, 0.60, 1.48, 3.0, 0.26, "关键设计", size=12, bold=True, color=GREEN)
add_text(new3, 6.95, 1.48, 3.0, 0.26, "工程实现", size=12, bold=True, color=GREEN)

# 双顶层 first: strict / unstrict comparison
add_text(new3, 0.72, 1.78, 5.9, 0.28, "双顶层：严格匹配与保底触发", size=12.2, bold=True, color=DARK)
add_text(new3, 0.72, 2.08, 5.9, 0.24, "同一个 top_ext_core，仅 TRIG_STRICT 参数不同。",
         size=9.0, color=GRAY)
add_text(new3, 0.72, 2.34, 2.4, 0.22, "top_strict（现场）", size=9.5, bold=True, color=GREEN)
add_text(new3, 3.35, 2.34, 2.5, 0.22, "top_unstrict（保底）", size=9.5, bold=True, color=GREEN)
add_rect(new3, 3.2, 2.32, 0.012, 0.62, BORDER, line=None)
add_text(new3, 0.72, 2.60, 2.4, 0.22, "严格匹配；", size=8.5, color=DARK)
add_text(new3, 0.72, 2.84, 2.4, 0.22, "非 one-hot 不触发（0x0F）", size=8.2, color=DARK)
add_text(new3, 3.35, 2.60, 2.5, 0.22, "非 one-hot 回落 0x80；", size=8.5, color=DARK)
add_text(new3, 3.35, 2.84, 2.5, 0.22, "保底版本", size=8.5, color=DARK)

sections = [
    ("外部信号源：Arduino 8 位计数器",
     ["0x00~0xFF 全码遍历，任意 8 位触发字可验证；",
      "1:2:…:128 频率阶梯；20 kHz 混叠 2.7 kHz。"]),
    ("游标交互：单步与连续移动",
     ["短按 1 px 精调；长按 400 ms 后 4 ms 连发；",
      "0~639 边界；内置 ÷40 / 外部 ×1；LED 与游标同源。"]),
]
for (title, bullets), y in zip(sections, [3.16, 4.54]):
    add_text(new3, 0.72, y, 5.9, 0.28, title, size=12.2, bold=True, color=DARK)
    for i, line in enumerate(bullets):
        add_text(new3, 0.72, y + 0.35 + i * 0.32, 5.9, 0.28, line,
                 size=9.3, color=DARK)

chips = [
    ("双渲染器", "内置 16 点/2 周期；外部 640 点/屏"),
    ("单时钟使能", "100 MHz 一个时钟；无 MMCM/CDC"),
    ("帧首锁存", "防撕裂；连续在帧首重武装"),
    ("双读口 BRAM", "渲染 + 游标 LED 同源"),
    ("游标时间读数", "T=±…us（仿真通过·上板待测）"),
    ("验证与测试", "7 个 testbench / 板级 / 混叠 / 资源时序 / 8 项调试"),
]
chip_positions = [(6.95, 1.78), (9.85, 1.78), (6.95, 3.10), (9.85, 3.10),
                  (6.95, 4.42), (9.85, 4.42)]
for (label, text), (cx, cy) in zip(chips, chip_positions):
    add_text(new3, cx, cy, 2.7, 0.22, label, size=10, bold=True, color=GREEN)
    add_text(new3, cx, cy + 0.30, 2.7, 0.72, text, size=8.8, color=DARK,
             line_spacing=1.05)

add_text(new3, 0.60, 5.95, 12.0, 0.22,
         "细节见 P5–P15。", size=9, color=GRAY)

new3.notes_slide.notes_text_frame.text = (
    "【系统设计与实现特色】关键设计：外部信号源、双顶层、游标交互；"
    "工程实现：双渲染器、单时钟、帧首锁存、双读口、时间读数、验证与测试。"
)

# --------------------------------------------------------------------------
# closing slide: replace the old highlights with 下一步
# --------------------------------------------------------------------------
closing = prs.slides[18]
# de-slop: "Thanks" repeats "谢谢观看"; remove it (also fixes the preview crop)
thanks_en = find_shape(closing, "thanks-en")
thanks_en._element.getparent().remove(thanks_en._element)
set_shape_text(find_shape(closing, "k-label"), "下一步")
next_items = [
    ("hi1", "双 buffer / 帧对齐：连续重捕不跳格"),
    ("hi2", "真预触发缓冲：外部中/右触发"),
    ("hi3", "协议解码 / 高级触发：I2C/SPI/UART"),
    ("hi4", "时间读数上板：T=±…us"),
]
for name, text in next_items:
    set_shape_text(find_shape(closing, name), text)
for name in ("hi1-num", "hi2-num", "hi3-num", "hi4-num", "hi5", "hi5-num"):
    sh = find_shape(closing, name)
    sh._element.getparent().remove(sh._element)
for name in ("hi1", "hi2", "hi3", "hi4"):
    find_shape(closing, name).left = Inches(6.604)

closing.notes_slide.notes_text_frame.text = (
    "【下一步】双 buffer/帧对齐、真预触发、协议解码/高级触发、时间读数上板。"
    "致谢，准备 4–5 分钟现场演示。"
)

# --------------------------------------------------------------------------
# renumber all pages
# --------------------------------------------------------------------------
total = len(prs.slides)
for i, slide in enumerate(prs.slides, start=1):
    for sh in slide.shapes:
        if sh.name == "pnum":
            set_shape_text(sh, f"{i:02d} / {total:02d}")
            break

# --------------------------------------------------------------------------
# normalize fonts (MiSans / JetBrains Mono are often missing on the venue PC)
# --------------------------------------------------------------------------
normalize_fonts(prs)

# --------------------------------------------------------------------------
# save
# --------------------------------------------------------------------------
OUT.parent.mkdir(parents=True, exist_ok=True)
prs.save(str(OUT))
print("saved:", OUT)
print("slides:", len(prs.slides))
