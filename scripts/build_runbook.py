# -*- coding: utf-8 -*-
"""
Build the printable 10-minute presentation + live-demo runbook DOCX.
"""
from __future__ import annotations

from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Inches, Pt, RGBColor

OUT = Path(r"D:\Documents\FPGA02workspace\output\决赛答辩-10分钟演讲与实物展示手册.docx")
DIP_IMG = Path(r"D:\Documents\FPGA02workspace\docs\fig\board_dip0_location.png")

GREEN = "00551F"
GREEN2 = "3E7C4F"
DARK = "1F2B23"
GRAY = "6B7A6E"
LIGHT = "EAF4EC"
BORDER = "B8D2BF"


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------
def set_run(run, text=None, size=10, bold=False, color=DARK, name="微软雅黑"):
    if text is not None:
        run.text = text
    run.font.name = name
    run.font.size = Pt(size)
    run.font.bold = bold
    if color:
        run.font.color.rgb = RGBColor.from_string(color)
    rPr = run._element.get_or_add_rPr()
    rFonts = rPr.find(qn("w:rFonts"))
    if rFonts is None:
        rFonts = OxmlElement("w:rFonts")
        rPr.insert(0, rFonts)
    rFonts.set(qn("w:eastAsia"), name)
    return run


def shade(cell, color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    tcPr.append(shd)


def set_cell_margins(cell, top=40, bottom=40, left=80, right=80):
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = tcPr.find(qn("w:tcMar"))
    if tcMar is None:
        tcMar = OxmlElement("w:tcMar")
        tcPr.append(tcMar)
    for name, value in (("top", top), ("bottom", bottom), ("left", left), ("right", right)):
        el = tcMar.find(qn(f"w:{name}"))
        if el is None:
            el = OxmlElement(f"w:{name}")
            tcMar.append(el)
        el.set(qn("w:w"), str(value))
        el.set(qn("w:type"), "dxa")


def border_bottom(paragraph, color=GREEN, sz=10):
    pPr = paragraph._p.get_or_add_pPr()
    pBdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single")
    bottom.set(qn("w:sz"), str(sz))
    bottom.set(qn("w:space"), "4")
    bottom.set(qn("w:color"), color)
    pBdr.append(bottom)
    pPr.append(pBdr)


def heading(doc, text, size=14, color=GREEN, space_before=14, space_after=4):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(space_before)
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.keep_with_next = True
    r = p.add_run()
    set_run(r, text, size=size, bold=True, color=color)
    border_bottom(p, color=color, sz=8)
    return p


def subheading(doc, text, size=11.5, color=GREEN2, space_before=10, space_after=3):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(space_before)
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.keep_with_next = True
    r = p.add_run()
    set_run(r, text, size=size, bold=True, color=color)
    return p


def prevent_table_splits(table):
    """Prevent rows from splitting across pages; repeat the header row."""
    for ri, row in enumerate(table.rows):
        trPr = row._tr.get_or_add_trPr()
        # Don't split a row across pages
        cant = OxmlElement("w:cantSplit")
        trPr.append(cant)
        if ri == 0:
            # Repeat header row on the next page
            hdr = OxmlElement("w:tblHeader")
            trPr.append(hdr)


def para(doc, text, size=10, color=DARK, bold=False, space_after=2, indent=None):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.line_spacing = 1.18
    if indent is not None:
        p.paragraph_format.left_indent = Inches(indent)
    r = p.add_run()
    set_run(r, text, size=size, bold=bold, color=color)
    return p


def bullet(doc, text, size=10, color=DARK):
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = 1.15
    r = p.add_run()
    set_run(r, text, size=size, color=color)
    return p


def add_table(doc, headers, rows, widths=None, font_size=9, header_size=9.5):
    table = doc.add_table(rows=1, cols=len(headers))
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = True
    for i, h in enumerate(headers):
        cell = table.rows[0].cells[i]
        cell.text = ""
        shade(cell, LIGHT)
        set_cell_margins(cell)
        r = cell.paragraphs[0].add_run()
        set_run(r, h, size=header_size, bold=True, color=GREEN)
    for row in rows:
        cells = table.add_row().cells
        for i, val in enumerate(row):
            cell = cells[i]
            cell.text = ""
            set_cell_margins(cell)
            r = cell.paragraphs[0].add_run()
            set_run(r, val, size=font_size, color=DARK)
    if widths:
        for i, w in enumerate(widths):
            for row in table.rows:
                row.cells[i].width = Inches(w)
    prevent_table_splits(table)
    return table


def callout(doc, title, lines, fill=LIGHT, title_color=GREEN):
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    prevent_table_splits(table)
    cell = table.rows[0].cells[0]
    cell.text = ""
    shade(cell, fill)
    set_cell_margins(cell, top=100, bottom=100, left=140, right=140)
    p = cell.paragraphs[0]
    p.paragraph_format.space_after = Pt(2)
    r = p.add_run()
    set_run(r, title, size=10.5, bold=True, color=title_color)
    for line in lines:
        p = cell.add_paragraph()
        p.paragraph_format.space_after = Pt(2)
        p.paragraph_format.line_spacing = 1.12
        r = p.add_run()
        set_run(r, line, size=9.5, color=DARK)
    return table


def add_page_number_footer(section):
    footer = section.footer
    p = footer.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    r = p.add_run()
    set_run(r, "8 通道数字时序分析装置 · 决赛答辩手册    ", size=8, color=GRAY)
    # PAGE field
    r2 = p.add_run()
    set_run(r2, "第 ", size=8, color=GRAY)
    r3 = p.add_run()
    set_run(r3, "", size=8, color=GRAY)
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = "PAGE"
    fld_end = OxmlElement("w:fldChar")
    fld_end.set(qn("w:fldCharType"), "end")
    r3._r.append(fld_begin)
    r3._r.append(instr)
    r3._r.append(fld_end)
    r4 = p.add_run()
    set_run(r4, " 页", size=8, color=GRAY)


# --------------------------------------------------------------------------
# document
# --------------------------------------------------------------------------
doc = Document()
section = doc.sections[0]
section.page_width = Cm(21.0)
section.page_height = Cm(29.7)
section.top_margin = Cm(1.8)
section.bottom_margin = Cm(1.6)
section.left_margin = Cm(1.9)
section.right_margin = Cm(1.9)

# Normal style
normal = doc.styles["Normal"]
normal.font.name = "微软雅黑"
normal.font.size = Pt(10)
normal.element.rPr.rFonts.set(qn("w:eastAsia"), "微软雅黑")
normal.paragraph_format.line_spacing = 1.15

add_page_number_footer(section)

# title block
p = doc.add_paragraph()
p.paragraph_format.space_before = Pt(0)
p.paragraph_format.space_after = Pt(2)
r = p.add_run()
set_run(r, "8 通道数字时序分析装置", size=22, bold=True, color=GREEN)
p = doc.add_paragraph()
p.paragraph_format.space_after = Pt(2)
r = p.add_run()
set_run(r, "决赛答辩手册 · 10 分钟演讲 + 实物展示", size=14, bold=True, color=GREEN2)
p = doc.add_paragraph()
p.paragraph_format.space_after = Pt(10)
r = p.add_run()
set_run(r, "2026 年 12 月 ｜ 参赛队：串联四个信号发生器 ｜ 队员A · 队员B", size=9, color=GRAY)
border_bottom(p, color=BORDER, sz=10)

para(doc, "本手册对应《8通道数字时序分析装置-决赛答辩-含连续采集.pptx》（16 页）。10 分钟版建议跳过第 2 页目录和第 14 页调试难点，把时间留给第 10 页现场演示和第 11 页连续采集。", size=9.5, color=GRAY, space_after=8)

# --------------------------------------------------------------------------
# 1. what changed
# --------------------------------------------------------------------------
heading(doc, "一、这次更新了什么")
bullet(doc, "新增第 11 页“板级测试：连续采集”：自动重触发机制 + 20 kHz 实测 + 时序图。")
bullet(doc, "第 3 / 5 / 9 页的“连续：仿真通过，上板待测”统一改为“板级验证通过 / 20 kHz 档板级验证通过”。")
bullet(doc, "第 5 / 8 页的“DIP0”统一改为“U3（小 DIP 最左第 1 位，SW_DIP7）”；第 8 页 LED 映射改为 D15/D14/D13 = captured / capturing / hold。")
bullet(doc, "封面和结尾日期改为 2026 年 12 月；页码改为 /16；16 页都写了演讲备注（含时间和现场演示提示）。")
bullet(doc, "10 分钟版不讲目录、不讲调试难点；外部 8 路和混叠如果在现场演示里没时间，用第 12/13 页图片讲。")

# --------------------------------------------------------------------------
# 2. 10-minute flow
# --------------------------------------------------------------------------
heading(doc, "二、10 分钟流程（含约 2.5 分钟现场演示）")
flow_rows = [
    ("0:00–0:25", "1", "开场：问好、报队伍/题目，一句话定位", "不看目录"),
    ("0:25–1:05", "3", "任务与指标：三档采样率、640×8 BRAM、触发字、三种位置、游标/LED、单次/连续", "强调都已上板"),
    ("1:05–1:45", "4", "架构五域 + 单 100 MHz 时钟、无 MMCM", "主数据流从左到右"),
    ("1:45–2:25", "5", "触发比较与捕获：XNOR 全等、单拍 trig_pulse、DONE 锁定", "U3 后面展开"),
    ("2:25–2:55", "6", "BRAM 1 写 2 读；帧首锁存窗口；S2 三种触发位置", "读延迟 2 拍补偿"),
    ("2:55–3:25", "7", "VGA 640×480@59.5；双渲染通道；TW/Fs 文字", "STEP=40 / STEP=1"),
    ("3:25–3:50", "8", "游标、长按连发、LED；D15/D14/D13 映射", "S5 不要按"),
    ("3:50–4:10", "9", "仿真 7/7 PASS；连续闭环已验证", "看单周期 trig_pulse"),
    ("4:10–6:40", "10", "现场演示 2.5 分钟（详见下一节）", "核心 + 连续"),
    ("6:40–7:15", "11", "连续采集机制与 20 kHz 实测（新页）", "7.1 Hz；不是实时滚动"),
    ("7:15–7:50", "12", "外部 8 路：Arduino 计数器、分压、J5、任意触发字", "频率阶梯 1:2:…:128"),
    ("7:50–8:10", "13", "混叠：CH0 22.7 kHz → 2.7 kHz", "验证奈奎斯特"),
    ("8:10–8:35", "15", "资源占用与时序收敛", "按实际烧的 bit 说"),
    ("8:35–8:50", "16", "总结、致谢，准备问答", "留约 1 分钟机动"),
]
add_table(doc, ["时间", "页码", "内容 / 动作", "备注"], flow_rows,
          widths=[0.95, 0.55, 4.1, 1.55], font_size=8.8)
para(doc, "合计约 8 分 50 秒，留 1 分 10 秒机动；之后是 5 分钟问答。若外部源现场演示顺利，可在第 10 页多花 20 秒，仍有余量。", size=8.8, color=GRAY, space_after=8)

# --------------------------------------------------------------------------
# 3. live demo
# --------------------------------------------------------------------------
heading(doc, "三、现场演示（第 10 页，约 2.5 分钟）")
subheading(doc, "3.1 上台前 5 分钟检查")
bullet(doc, "烧录 top_unstrict.bit；屏幕显示 TW=80、Fs=100kHz；8 行波形正常。")
bullet(doc, "8 个大拨码：只把最左边（bit7）拨 ON，即 0x80；其余 OFF。")
bullet(doc, "小 DIP 块最左第 1 位 U3：先 OFF（单次）；S4 先 100kHz；S2 左触发；S1 内置；S6 复位看画面。")
bullet(doc, "S5 贴胶带，全程不要按。")
bullet(doc, "若演示外部：Arduino 上电，串口看到心跳；8 路 1k+2k 分压；J5 15/17/19/21/23/25/27/29；两块板共地。")
bullet(doc, "显示器 640×480 能锁定；备用视频、bit 文件、PPT 都放桌面。")

subheading(doc, "3.2 演示步骤")
demo_rows = [
    ("1", "S6 复位", "8 行波形；TW=80、Fs=100kHz；K3/L1 常亮", "内置 walking-1；640 点缓存；屏幕上 16 点=2 周期"),
    ("2", "改触发字 0x80 → 0x40（或 0x01）", "约 10 ms 后自动重捕；TW 变 40/01；橙线在新位置", "8 位全等比较；命中即触发；改拨码自动重新武装"),
    ("3", "按 S2 三次", "橙线 0 → 320 → 639；波形本身不变", "三种触发位置只改窗口起点 start_addr"),
    ("4", "按 S3 / S0，短按再长按", "白线移动；通道 LED 跟着变；长按连发", "游标 0~639；内置 ÷40 取到正确样点；LED 与游标同源"),
    ("5", "按 S4 三档", "Fs=100k → 50k → 20k；内置波形形状不变", "源和采样同源；形状不变是正常的"),
    ("6", "U3 拨 ON（保持 S4=20k）", "K3/L1 约 7.1 Hz 闪（亮≈108ms、灭≈32ms）；M1 互补每轮亮≈32ms；画面每≈140ms 重捕", "连续 = 保持100ms → 等帧首 → auto_restart → 再捕获；不是实时滚动"),
    ("7", "U3 拨回 OFF", "K3/L1 常亮；画面冻结；等 5 秒确认不闪", "单次模式"),
    ("8", "可选：S1 切外部", "8 行频率阶梯；改 TW 自动重捕；S4 切 20k 看 CH0 变粗", "Arduino 8 位计数器；任意 8 位触发字；20k 混叠"),
]
add_table(doc, ["步骤", "操作", "预期现象", "一句话"], demo_rows,
          widths=[0.4, 1.35, 2.5, 2.85], font_size=8.5)
para(doc, "如果只有 2 分钟：做 1 / 2 / 3 / 4 / 6 / 7；外部和混叠用第 12/13 页讲。", size=8.8, color=GRAY, space_after=6)

subheading(doc, "3.3 开关与灯（只记这几句）")
bullet(doc, "U3：小 DIP 块最左第 1 位（官方 SW_DIP7）。ON=连续，OFF=单次。大拨码 SW0~SW7 是触发字，不是 U3。")
bullet(doc, "S1 源；S2 触发位置；S3/S0 游标左右；S4 档位；S6 复位；S5 禁止（PROG/擦除配置专用）。")
bullet(doc, "状态灯：K3（D15）= captured；M1（D14）= capturing；L1（D13）= hold。K3 和 L1 同源，必须一起亮灭；M1 与它们互补。")
bullet(doc, "8 个通道灯 = 游标处 8 路电平，不是状态灯。")
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_before = Pt(4)
p.add_run().add_picture(str(DIP_IMG), width=Inches(3.1))
cap = doc.add_paragraph()
cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
cap.paragraph_format.space_after = Pt(4)
r = cap.add_run()
set_run(r, "图：小 DIP 最左第 1 位（丝印 U3，官方手册 SW_DIP7）；ON=连续，OFF=单次。", size=8, color=GRAY)

subheading(doc, "3.4 翻车应急")
bullet(doc, "没图 / 一直滚：确认烧的是 top_unstrict；TW 拨一个 one-hot（0x80 / 0x40 / … / 0x01）；S6 复位；S5 没被按。")
bullet(doc, "连续灯不闪：U3 是否 ON；S4 是否 20k（100k 档灭只有 6.4 ms，几乎看不出）；K3/L1 是否同亮同灭。")
bullet(doc, "外部全 1 / 全 0：先查共地，再查 J5 引脚顺序，再查 1k/2k 分压，再确认 Arduino 烧的是信号源 sketch。")
bullet(doc, "外部没波形：串口看心跳；S1 是否切到外部；用第 12/13 页备用。")
bullet(doc, "按了 S5：重新烧 bit；不要在台上调线、不要在台上改代码。")
bullet(doc, "时间不够：跳过外部，把最后 30 秒留给连续；第 14 页留问答。")

# --------------------------------------------------------------------------
# 4. continuous deep-dive
# --------------------------------------------------------------------------
heading(doc, "四、连续采集：关键数字与口径")
subheading(doc, "4.1 一句话")
para(doc, "连续模式 = “捕获 640 点 → captured 保持 100 ms → 等 VGA 帧首 → auto_restart 1 拍 → 回 IDLE 等下一次触发 → 再捕获”。它是自动重触发，不是实时滚动。", size=9.5)
subheading(doc, "4.2 关键数字")
add_table(doc, ["项", "值", "说明"], [
    ("保持时间", "100 ms", "HOLD_CNT=10,000,000 @100MHz；固定 wall-clock，与采样率无关"),
    ("帧首等待", "0~16.8 ms（平均 8.4 ms）", "VGA 一帧 16.8 ms；restart 只在帧首发 1 拍"),
    ("采集", "32 ms @20kHz", "640 点 × 50 µs"),
    ("周期", "≈140 ms", "100 + 8.4 + 32"),
    ("刷新率", "≈7.1 Hz", "1 / 0.140 s"),
    ("K3 / L1", "亮≈108 ms、灭≈32 ms", "captured / hold 同源"),
    ("M1", "每轮亮≈32 ms", "capturing；与 K3/L1 互补"),
], widths=[1.1, 1.8, 3.5], font_size=8.8)
para(doc, "三档对比（同一套逻辑，仅采集时间不同）：", size=9, color=GRAY, space_after=2)
add_table(doc, ["Fs", "640 点采集", "K3/L1 灭", "周期（约）", "闪烁", "M1 亮"], [
    ("100 kHz", "6.4 ms", "6.4 ms", "≈115 ms", "≈8.7 Hz", "6.4 ms"),
    ("50 kHz", "12.8 ms", "12.8 ms", "≈121 ms", "≈8.2 Hz", "12.8 ms"),
    ("20 kHz", "32 ms", "32 ms", "≈140 ms", "≈7.1 Hz", "32 ms"),
], widths=[0.8, 1.0, 0.95, 0.95, 0.75, 0.75], font_size=8.6)
para(doc, "100 kHz 档 K3/L1 占空比约 94%，看起来像常亮；验收连续模式用 20 kHz。上板证据：20.87 s 录像，OSD 显示 TW=01、Fs=20kHz；对 LED 区域做亮度统计，约 7 Hz 周期。", size=8.8, color=GRAY, space_after=6)

subheading(doc, "4.3 三个必说的边界")
bullet(doc, "不是实时滚动；周期源 + 固定 TW 画面看起来一样，看 K3/L1 闪烁或改 TW 来验证。")
bullet(doc, "单 buffer + 帧首锁存：restart 在帧首，与 sample_en 不同步；重捕瞬间可能“跳一格”，不是触发错误。")
bullet(doc, "保持期间不响应新触发；对周期/慢变信号足够，对突发窄事件可能漏。双 buffer 是后续改进方向。")
bullet(doc, "tb_top_ext D 段以事件等待验证闭环，未断言精确 100 ms / 帧首对齐；上板用 LED 和视频验证。若被问验证严谨性，可主动说“后续可加 hold/frame 断言”。")

subheading(doc, "4.4 连续模式常见追问")
qa_cont = [
    ("为什么保持 100 ms？", "保证新波形至少完整显示几帧（一帧 16.8 ms，100 ms≈6 帧），同时让 LED 闪烁肉眼可见；固定 wall-clock，不随 Fs 变。更短会闪太快/看不清，更长刷新慢。"),
    ("为什么用 20 kHz 验收？", "灭的时间 = 采集时间。100 kHz 只有 6.4 ms、占空比约 94%，看着像常亮；20 kHz 灭 32 ms，肉眼明显。"),
    ("连续能用于外部吗？", "能，自动重触发逻辑独立于源。但外部任意信号中/右触发有预触发回绕限制；建议 100 kHz + 左触发；20 kHz 档 CH0 会混叠。"),
    ("为什么 K3 和 L1 一起闪？", "K3=captured、L1=hold，同源；M1=capturing 与它们互补。"),
    ("能改成双 buffer 吗？", "能：增加 1 个 RAMB18 或复制存储，后台采集、前台显示，帧首交换；代价是资源和控制复杂度。当前是资源与复杂度的取舍。"),
    ("保持期间会漏触发吗？", "会。为保证显示完整，保持期间不采集、不响应新触发；对周期/慢变信号没问题，对突发窄事件可能漏。要完全不漏需双 buffer 或缩短 hold。"),
]
add_table(doc, ["问题", "回答要点"], qa_cont, widths=[1.55, 4.85], font_size=8.8)

# --------------------------------------------------------------------------
# 5. general Q&A
# --------------------------------------------------------------------------
heading(doc, "五、其他高频问答")
qa_general = [
    ("为什么单时钟？", "100 MHz 单时钟，25 MHz 像素节拍用每 4 拍一个 pix_en，100 kHz 采样节拍用每 1000 拍一个 shift_en；不生成派生时钟，避免 MMCM/CDC 问题。"),
    ("为什么是 640 点？", "VGA 一行 640 列，1 列 1 样点；内置渲染 STEP=40 只画 16 点，是为了把 2 个 8 步周期放大看清。"),
    ("为什么用 2×RAMB18？", "1 写 2 读：渲染和游标各一个读口；需要复制存储/双读口。"),
    ("中/右触发对外部有限制？", "capture_ctrl 是触发后采 640 点，中/右窗口前半段靠环形回绕，外部非周期信号会看到尾部数据覆盖；演示先用左触发。真预触发缓冲是改进方向。"),
    ("strict / unstrict 区别？", "同一个 top_ext_core，只差 TRIG_STRICT。unstrict 非 one-hot 回落 0x80 保底；strict 只有全 0 回落，其他非 one-hot 永不触发，用于负向测试。"),
    ("资源/时序数字？", "top_unstrict：LUT 742 / FF 536 / RAMB18×2 / IOB 49，WNS +0.748 ns / WHS +0.122 ns；top_strict：LUT 764，WNS +0.810 ns / WHS +0.023 ns；100 MHz 收敛，DRC/Methodology 0。"),
    ("外部 8 路怎么接？", "Arduino D2~D9；每路 1 kΩ + 2 kΩ 分压 5 V→3.33 V；接 J5 的 15/17/19/21/23/25/27/29 奇数脚；两块板共地。CH0≈22.7 kHz … CH7≈175 Hz，1:2:…:128。"),
    ("20 kHz 混叠怎么算？", "CH0≈22.7 kHz，Fs=20 kHz，f>Fs/2，混叠到 |22.7−20|=2.7 kHz；不是档位坏了，正好验证采样定理。"),
    ("为什么 100 kHz 档内置波形不变？", "内置源和采样时钟同源，改档只是改时基；波形形状不变是正常的。外部固定频率信号才看得出疏密变化。"),
    ("为什么没有实时滚动？", "逻辑分析仪的 normal 模式：触发捕获后冻结；连续模式是自动重触发，不是流式实时显示。流式显示对缓存带宽/VGA 刷新要求更高。"),
    ("S5 是什么？", "PROG/擦除配置专用键，不是空闲 IO；按了会擦 bit，所以贴胶带。"),
    ("为什么 8 个通道灯和状态灯分开？", "通道灯显示游标处 8 路电平；状态灯显示 captured/capturing/hold。功能不同，不能混。"),
]
add_table(doc, ["问题", "回答要点"], qa_general, widths=[1.55, 4.85], font_size=8.6)

# --------------------------------------------------------------------------
# 6. checklist
# --------------------------------------------------------------------------
heading(doc, "六、上台前 10 分钟清单")
checks = [
    "□ 烧 top_unstrict.bit；屏幕 TW=80、Fs=100kHz；8 行波形正常。",
    "□ 大拨码 0x80；小 DIP U3 OFF；S4=100k；S2 左；S1 内置；S6 复位过。",
    "□ S5 贴胶带；备用 bit / 视频 / PPT 在桌面。",
    "□ 外部源（若用）：Arduino 上电，串口心跳；共地；J5 15~29 奇数脚；1k+2k 分压。",
    "□ 演示前把 U3 拨到 ON 试一次 20k：K3/L1 应闪、M1 互补；再拨回 OFF 冻结。",
    "□ 打开演讲者视图，确认备注、计时、翻页器；把手机静音。",
    "□ 排练 2 遍：一遍完整 10 分钟，一遍 3 分钟精简（只讲 1/3/4/5/10/11/12/16）。",
    "□ 不要在台上按 S5、不要现场改线、不要现场烧录。",
]
for c in checks:
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(2)
    r = p.add_run()
    set_run(r, c, size=9.2, color=DARK)

# --------------------------------------------------------------------------
# appendix one-page card
# --------------------------------------------------------------------------
doc.add_page_break()
heading(doc, "附：一页纸操作卡（可打印放在桌边）")
callout(doc, "按键 / 开关", [
    "S1 源（内置/外部）　S2 触发位置　S3 游标左　S0 游标右",
    "S4 档位（100k/50k/20k）　U3 单次/连续　S6 复位　S5 禁止！",
    "大拨码 SW0~SW7 = 触发字；最左是 bit7（0x80）。",
    "U3 = 小 DIP 块最左第 1 位（SW_DIP7）；ON=连续，OFF=单次。",
    "状态灯：K3/L1 = captured/hold；M1 = capturing。K3/L1 同源，M1 互补。",
    "8 个通道灯 = 游标处 8 路电平；不是状态灯。",
], fill=LIGHT, title_color=GREEN)
para(doc, "", space_after=0)
callout(doc, "10 分钟版", [
    "跳过第 2 页（目录）和第 14 页（调试难点）；第 10 页现场演示约 2.5 分钟；第 11 页讲连续采集。",
    "顺序：1 → 3 → 4 → 5 → 6 → 7 → 8 → 9 → 10(演示) → 11 → 12 → 13 → 15 → 16。",
    "演示卡：复位 → 改 TW → S2 → 游标/LED → S4 → U3 连续 → U3 回单次；外部可选。",
    "连续关键数：保持 100 ms；20 kHz 采集 32 ms；K3/L1 亮≈108/灭≈32 ms；约 7.1 Hz；M1 互补。",
    "一句话：连续是自动重触发，不是实时滚动；100 kHz 灭 6.4 ms 看起来像常亮，验收用 20 kHz。",
], fill="F7FAF7", title_color=GREEN2)

# save
OUT.parent.mkdir(parents=True, exist_ok=True)
doc.save(str(OUT))
print("saved:", OUT)
