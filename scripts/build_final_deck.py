# -*- coding: utf-8 -*-
"""
Build the final-round deck from the existing 15-slide deck:
  - add one slide: 板级测试：连续采集
  - update statuses that still say 连续采集“上板待测”
  - correct U3 / LED naming related to continuous mode
  - update cover/closing date to 2026-12
  - renumber pages
  - add 10-minute presentation / live-demo speaker notes
"""
from __future__ import annotations

import copy
from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_LINE_DASH_STYLE
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.opc.constants import RELATIONSHIP_TYPE as RT
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

SRC = Path(r"D:\xwechat_files\wxid_xm6qg535evf612_45c9\msg\file\2026-12\8 通道数字时序分析装置 · (1).pptx")
OUT = Path(r"D:\Documents\FPGA02workspace\output\8通道数字时序分析装置-决赛答辩-含连续采集.pptx")

GREEN = "00551F"
GREEN2 = "3E7C4F"
DARK = "1F2B23"
GRAY = "6B7A6E"
LIGHT_GREEN = "EAF4EC"
BORDER = "D6E3D8"
PALE_BLUE = "DCEFD9"
AMBER = "B7791F"
BASELINE = "9AA79D"


# --------------------------------------------------------------------------
# low-level helpers
# --------------------------------------------------------------------------
def find_shape(slide, name):
    for sh in slide.shapes:
        if sh.name == name:
            return sh
    raise KeyError(name)


def set_shape_text(shape, text):
    """Set text while keeping the first run's formatting."""
    tf = shape.text_frame
    p = tf.paragraphs[0]
    if p.runs:
        p.runs[0].text = text
        # remove extra runs, if any
        for r in p.runs[1:]:
            r._r.getparent().remove(r._r)
    else:
        r = p.add_run()
        r.text = text
    # remove extra paragraphs, if any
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


def add_rect(slide, x, y, w, h, fill, line=None, line_w=0.75):
    sh = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y),
                                Inches(w), Inches(h))
    sh.fill.solid()
    sh.fill.fore_color.rgb = RGBColor.from_string(fill)
    if line:
        sh.line.color.rgb = RGBColor.from_string(line)
        sh.line.width = Pt(line_w)
    else:
        sh.line.fill.background()
    return sh


def add_line(slide, x1, y1, x2, y2, color=BASELINE, width=0.75, dash=None):
    ln = slide.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(x1), Inches(y1),
                                    Inches(x2), Inches(y2))
    ln.line.color.rgb = RGBColor.from_string(color)
    ln.line.width = Pt(width)
    if dash is not None:
        ln.line.dash_style = dash
    return ln


def duplicate_slide(prs, src_index):
    """Duplicate a slide including its picture relationships (background + logo)."""
    src = prs.slides[src_index]
    dest = prs.slides.add_slide(src.slide_layout)

    # remove default placeholders/shapes
    for sh in list(dest.shapes):
        sh._element.getparent().remove(sh._element)

    # remember old->new relationship ids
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

    # copy background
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

    # copy shapes
    for sh in src.shapes:
        el = copy.deepcopy(sh._element)
        remap_rids(el)
        dest.shapes._spTree.append(el)

    return dest


# --------------------------------------------------------------------------
# load and build
# --------------------------------------------------------------------------
prs = Presentation(str(SRC))
total_before = len(prs.slides)

# ---- duplicate slide 3 (clean content slide: background + logo + base chrome),
#      then move it to position 11 (after slide 10).
new_slide = duplicate_slide(prs, 2)
sldIdLst = prs.slides._sldIdLst
new_sldId = sldIdLst[-1]
sldIdLst.remove(new_sldId)
sldIdLst.insert(10, new_sldId)  # 0-based: after the 10th existing slide
assert len(prs.slides) == total_before + 1
assert prs.slides[10] is new_slide

# strip the copied slide 3 content; keep only chrome
KEEP = {"title", "ul-thin", "ul-thick", "logo", "sec", "pnum"}
for sh in list(new_slide.shapes):
    if sh.name not in KEEP:
        sh._element.getparent().remove(sh._element)

set_shape_text(find_shape(new_slide, "title"), "板级测试：连续采集")
set_shape_text(find_shape(new_slide, "sec"), "04 · 验证与测试")

# --------------------------------------------------------------------------
# new slide content: left explanation — concise, one paragraph as requested
# --------------------------------------------------------------------------
left_tb = new_slide.shapes.add_textbox(Inches(0.67), Inches(1.62), Inches(5.65), Inches(4.55))
left_tf = left_tb.text_frame
left_tf.word_wrap = True
left_tf.margin_left = 0
left_tf.margin_right = 0
left_tf.margin_top = 0
left_tf.margin_bottom = 0
left_tf.vertical_anchor = MSO_ANCHOR.TOP

left_paras = [
    [("单次 / 连续采集", True),
     ("由 SW_DIP7（引脚 U3，板上小 DIP 块最左位）切换，0 为单次、1 为连续。", False)],
    [("连续模式", True),
     ("下，auto_rearm 在 captured 后计数 100 ms，再等待 VGA 帧首输出 restart，capture_ctrl 回到 IDLE 重新等触发，形成“捕获—保持—自动重武装—再捕获”循环。", False)],
    [("20 kHz 档", True),
     ("：640 点采集 32 ms；状态灯 K3（captured）与 L1（hold）每轮熄灭约 32 ms、点亮约 108 ms，周期约 140 ms（约 7.1 Hz）；D14/M1（capturing）正好互补，每轮亮 32 ms。", False)],
    [("拨回单次", True),
     ("后 K3/L1 常亮、不再闪烁，画面冻结。", False)],
]
for i, runs in enumerate(left_paras):
    p = left_tf.paragraphs[0] if i == 0 else left_tf.add_paragraph()
    p.line_spacing = 1.20
    p.space_after = Pt(7)
    for text, bold in runs:
        r = p.add_run()
        r.text = text
        set_run_font(r, font="微软雅黑", size=14.5, bold=bold, color=DARK)

# --------------------------------------------------------------------------
# new slide content: right timing card
# --------------------------------------------------------------------------
# card
add_rect(new_slide, 6.55, 1.55, 6.0, 4.82, "FFFFFF", line=BORDER, line_w=1.0)

add_text(new_slide, 6.78, 1.63, 4.2, 0.30,
         "连续模式时序（20 kHz 档）", size=12.5, bold=True, color=GREEN2)

# "实测 7.1 Hz" pill
add_rect(new_slide, 11.10, 1.67, 1.22, 0.24, LIGHT_GREEN, line=None)
add_text(new_slide, 11.10, 1.67, 1.22, 0.24,
         "实测 7.1 Hz", size=8.5, bold=True, color=GREEN,
         align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)

# waveform area coordinates
x0, x1 = 7.95, 12.30
span = x1 - x0
cycle_ms = 140.4
hold_ms = 100.0
wait_ms = 8.4
capture_ms = 32.0
x_hold_end = x0 + span * hold_ms / cycle_ms
x_restart = x0 + span * (hold_ms + wait_ms) / cycle_ms
x_capture_end = x1

# row labels
add_text(new_slide, 6.75, 2.36, 1.05, 0.24,
         "K3 / L1", size=10.5, bold=True, color=DARK)
add_text(new_slide, 6.75, 2.60, 1.15, 0.20,
         "captured / hold", size=8.0, color=GRAY, font="JetBrains Mono")
add_text(new_slide, 6.75, 3.26, 1.05, 0.24,
         "M1", size=10.5, bold=True, color=DARK)
add_text(new_slide, 6.75, 3.50, 1.15, 0.20,
         "capturing", size=8.0, color=GRAY, font="JetBrains Mono")
add_text(new_slide, 6.75, 4.14, 1.15, 0.24,
         "frame_start", size=9.5, bold=True, color=DARK, font="JetBrains Mono")
add_text(new_slide, 6.75, 4.38, 1.15, 0.20,
         "VGA 帧首 · 16.8 ms", size=8.0, color=GRAY)

# baseline lines
add_line(new_slide, x0, 2.95, x1, 2.95, BASELINE, 0.75)
add_line(new_slide, x0, 3.85, x1, 3.85, BASELINE, 0.75)
add_line(new_slide, x0, 4.84, x1, 4.84, BASELINE, 0.75)

# K3/L1 high: dark green for the 100 ms hold, light green for the frame wait
add_rect(new_slide, x0, 2.55, x_hold_end - x0, 0.40, GREEN, line=None)
add_rect(new_slide, x_hold_end, 2.55, x_restart - x_hold_end, 0.40, "A9D2B4", line=None)

# M1 high during capture
add_rect(new_slide, x_restart, 3.45, x_capture_end - x_restart, 0.40, AMBER, line=None)

# frame_start ticks: 7.6 + 16.8*k ms (so the first tick after 100 ms is at 108.4 ms)
tick_w = 0.018
for k in range(0, 9):
    t = 7.6 + 16.8 * k
    if t > cycle_ms:
        continue
    xx = x0 + span * t / cycle_ms
    restart_tick = abs(t - 108.4) < 0.2
    add_rect(new_slide, xx - (0.015 if restart_tick else tick_w / 2),
             4.55 if not restart_tick else 4.50,
             0.030 if restart_tick else tick_w,
             0.35 if not restart_tick else 0.42,
             AMBER if restart_tick else "7E8C81", line=None)

# restart guide
add_line(new_slide, x_restart, 2.45, x_restart, 4.90,
         AMBER, 0.75, dash=MSO_LINE_DASH_STYLE.DASH)
add_text(new_slide, 9.60, 4.96, 2.15, 0.22,
         "auto_restart（1 拍）", size=8.5, bold=True, color=AMBER,
         font="JetBrains Mono", align=PP_ALIGN.RIGHT)

# annotations above the waveform rows
add_text(new_slide, 7.65, 2.13, 1.55, 0.22,
         "冻结保持 100 ms", size=8.5, bold=True, color=GREEN)
add_text(new_slide, 10.95, 2.13, 1.30, 0.22,
         "采集 32 ms", size=8.5, bold=True, color=AMBER)

# legend
add_rect(new_slide, 6.78, 5.34, 0.10, 0.10, GREEN, line=None)
add_text(new_slide, 6.92, 5.29, 1.05, 0.20,
         "保持 100 ms", size=8.5, color=DARK)
add_rect(new_slide, 7.98, 5.34, 0.10, 0.10, "A9D2B4", line=None)
add_text(new_slide, 8.12, 5.29, 1.40, 0.20,
         "等帧首 0~16.8 ms", size=8.5, color=DARK)
add_rect(new_slide, 9.55, 5.34, 0.10, 0.10, AMBER, line=None)
add_text(new_slide, 9.69, 5.29, 0.95, 0.20,
         "采集 32 ms", size=8.5, color=DARK)

# summary
add_text(new_slide, 6.78, 5.60, 5.1, 0.30,
         "一轮 ≈ 140 ms → 7.1 Hz", size=12.5, bold=True, color=GREEN)

# --------------------------------------------------------------------------
# status updates in existing slides
# --------------------------------------------------------------------------
# slide 3 table cell
for sh in prs.slides[2].shapes:
    if sh.has_table:
        cell = sh.table.rows[7].cells[1]
        # one run, keep its formatting
        cell.text_frame.paragraphs[0].runs[0].text = "单次：板级已验证；连续：20 kHz 档板级验证通过"

# slide 5 body + arrow label
set_shape_text(
    find_shape(prs.slides[4], "m3-body"),
    "IDLE → CAPTURE → DONE；DONE 锁定画面。单次/连续均已板级验证，连续在 20 kHz 档自动重触发。",
)
set_shape_text(find_shape(prs.slides[4], "a3-t"), "U3 = 1 自动重触发")

# slide 8: U3 naming + exact LED mapping
set_shape_text(
    find_shape(prs.slides[7], "lead"),
    "全部测量交互由 4 枚按键与拨码完成：S3 / S0 移动游标，S2 切换触发位置，S4 切换采样率，U3 选择单次或连续。",
)
set_shape_text(
    find_shape(prs.slides[7], "m3-body"),
    "LD0~LD7 显示游标处 8 通道电平；D15/D14/D13 = captured / capturing / hold。",
)

# slide 9 status box
status = find_shape(prs.slides[8], "status-text")
p0, p1 = status.text_frame.paragraphs[0], status.text_frame.paragraphs[1]
p0.runs[0].text = "单次采集："
p0.runs[1].text = "已完成板级验证"
p1.runs[0].text = "连续采集："
p1.runs[1].text = "板级验证通过"

# cover + closing date
set_shape_text(find_shape(prs.slides[0], "date"), "2026 年 12 月")
set_shape_text(find_shape(prs.slides[-1], "date"), "2026 年 12 月 · Sun Yat-Sen University")

# --------------------------------------------------------------------------
# renumber pages
# --------------------------------------------------------------------------
total = len(prs.slides)
for i, slide in enumerate(prs.slides, start=1):
    for sh in slide.shapes:
        if sh.name == "pnum":
            set_shape_text(sh, f"{i:02d} / {total:02d}")
            break

# --------------------------------------------------------------------------
# speaker notes: 10-minute flow + live demo cues
# --------------------------------------------------------------------------
notes = {
    1: "【0:00–0:25】开场。问好，报队伍与题目。一句话定位：基于 EGO1 的 8 通道数字时序分析装置，完成触发捕获、VGA 波形、游标/LED 测量；单次与连续采集均已上板验证。10 分钟版从这里开始。",
    2: "【10 分钟版跳过】目录页。时间充裕时 10 秒带过；超时直接跳到第 3 页。",
    3: "【0:25–1:05】任务与指标。读表：20/50/100 kHz、640×8 BRAM、外部任意 8 位 / 内置 one-hot、三种触发位置、游标+LED、单次/连续。强调：档位、文字、外部源、单次/连续都已上板，不是只仿真。",
    4: "【1:05–1:45】架构五域：采样、触发捕获、BRAM/窗口、VGA 渲染、交互。主数据流从左到右；游标走第二读口。加分句：全工程只有一个 100 MHz 时钟，25 MHz 像素节拍与 100 kHz 采样节拍都用使能实现，无 MMCM、无跨时钟域。",
    5: "【1:45–2:25】触发与捕获。拨码触发字两级同步；XNOR 全等比较，命中出单拍 trig_pulse；DONE 锁定画面。单次/连续均已上板；连续由 U3（小 DIP 最左第 1 位）置 ON 打开，第 11 页展开。",
    6: "【2:25–2:55】BRAM 与窗口。640×8 环形缓存，1 写 2 读；帧首锁存窗口，一帧内地址稳定，避免撕裂；S2 三种触发位置只改 start_addr；读延迟 2 拍已在地址上补偿。",
    7: "【2:55–3:25】VGA 与渲染。640×480@59.5，25 MHz 像素使能；内置 STEP=40（16 点=2 周期），外部 STEP=1（640 点）；text_overlay 叠加 TW/Fs。双渲染器共享 BRAM 读口。",
    8: "【3:25–3:50】交互。按键消抖 10 ms；长按 400 ms 后连发；cursor_x 0~639，内置 ÷40、外部 ×1；LED 走第二读口，与游标同源；D15/D14/D13 = captured/capturing/hold。提醒：S5 是配置键，不要按。",
    9: "【3:50–4:10】仿真。7/7 PASS；重点看 trig_pulse 单周期、与采样使能同拍。连续闭环已在 tb_top_ext D 段验证，并完成 20 kHz 档上板验证。",
    10: "【4:10–6:40】现场演示（约 2.5 分钟）。先说明转到实物。按演示卡：S6 复位 → 内置 8 路/OSD → 改触发字自动重捕 → S2 三种触发位置 → 游标+LED → S4 三档 → U3 连续（K3/L1 闪烁、M1 互补）→ 拨回单次冻结。若外部源已接好，可加 S1 切外部、频率阶梯与任意触发字（约 20 秒）；时间不够就用第 12/13 页讲外部和混叠。",
    11: "【6:40–7:15】连续采集机制与实测。U3（小 DIP 最左第 1 位，SW_DIP7）ON=连续；captured 保持 100 ms（10,000,000 拍，固定 wall-clock）→ 等 VGA 帧首（0~16.8 ms）→ auto_restart 1 拍 → 回 IDLE 再捕获。20 kHz：640×50 µs=32 ms；K3/L1 亮≈108 ms、灭≈32 ms，约 7.1 Hz；M1 互补每轮亮 32 ms。强调：这是自动重触发，不是实时滚动；100 kHz 档灭仅 6.4 ms，肉眼近乎常亮，验收用 20 kHz。",
    12: "【7:15–7:50】外部 8 路。Arduino 8 位计数器 D2~D9；1 kΩ+2 kΩ 分压 5 V→3.3 V；J5 15/17/19/21/23/25/27/29；共地。频率阶梯 CH0≈22.7 kHz → CH7≈175 Hz；任意 8 位触发字都能命中；改拨码自动重捕。",
    13: "【7:50–8:10】混叠。CH0 22.7 kHz，100 kHz 采样正常；20 kHz 采样时 f>Fs/2，混叠到 |22.7−20|=2.7 kHz。不是档位坏了，正好验证采样定理。",
    14: "【10 分钟版跳过】关键技术难点：BRAM 2 拍读延迟、游标 ÷40、复位鬼影、REQP-1840。留作问答；正常答辩不展开。",
    15: "【8:10–8:35】资源/时序。top_unstrict：LUT 742、FF 536、RAMB18×2、IOB 49；WNS +0.748 ns、WHS +0.122 ns；100 MHz 收敛，DRC/Methodology 0。若用 top_strict：LUT 764、WNS +0.810 ns、WHS +0.023 ns。按实际烧的 bit 说。",
    16: "【8:35–8:50】收束：8 通道采集 + 触发捕获 + BRAM/VGA + 游标/LED + 单次/连续 + 外部测试。致谢，准备提问。预留约 1 分钟机动时间。",
}
for i, slide in enumerate(prs.slides, start=1):
    slide.notes_slide.notes_text_frame.text = notes.get(i, "")

# --------------------------------------------------------------------------
# save
# --------------------------------------------------------------------------
OUT.parent.mkdir(parents=True, exist_ok=True)
prs.save(str(OUT))
print("saved:", OUT)
print("slides:", len(prs.slides))
