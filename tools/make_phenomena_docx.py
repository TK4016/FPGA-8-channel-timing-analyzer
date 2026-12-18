# -*- coding: utf-8 -*-
"""Generate the report-ready DOCX for external-8ch / sampling phenomena."""
from docx import Document
from docx.shared import Pt, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml.ns import qn

OUT = r"D:\Documents\FPGA02workspace\docs\10-外部8路与采样显示现象说明.docx"


def set_run_font(run, name="宋体", size=10.5, bold=False):
    run.font.name = name
    run.font.size = Pt(size)
    run.bold = bold
    run._element.rPr.rFonts.set(qn("w:eastAsia"), name)


def heading(doc, text, level=1):
    p = doc.add_heading(level=level)
    r = p.add_run(text)
    set_run_font(r, "微软雅黑", 15 if level == 1 else 12.5, True)
    return p


def para(doc, text, bold=False, size=10.5, align=None):
    p = doc.add_paragraph()
    if align is not None:
        p.alignment = align
    r = p.add_run(text)
    set_run_font(r, "宋体", size, bold)
    p.paragraph_format.space_after = Pt(4)
    return p


def bullet(doc, text):
    p = doc.add_paragraph(style="List Bullet")
    r = p.add_run(text)
    set_run_font(r, "宋体", 10.5)
    return p


def table(doc, headers, rows, widths=None, font_size=9):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = ""
        p = hdr[i].paragraphs[0]
        r = p.add_run(h)
        set_run_font(r, "微软雅黑", font_size, True)
    for row in rows:
        cells = t.add_row().cells
        for i, val in enumerate(row):
            cells[i].text = ""
            p = cells[i].paragraphs[0]
            r = p.add_run(str(val))
            set_run_font(r, "宋体", font_size)
    if widths:
        for i, w in enumerate(widths):
            for row in t.rows:
                row.cells[i].width = Cm(w)
    return t


doc = Document()
# global style
style = doc.styles["Normal"]
style.font.name = "宋体"
style.font.size = Pt(10.5)
style.element.rPr.rFonts.set(qn("w:eastAsia"), "宋体")

# page margins
for section in doc.sections:
    section.top_margin = Cm(2.2)
    section.bottom_margin = Cm(2.2)
    section.left_margin = Cm(2.4)
    section.right_margin = Cm(2.4)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("外部 8 路接入与采样显示现象说明")
set_run_font(r, "微软雅黑", 20, True)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("——设计报告“现象分析 / 测试结果”章节素材")
set_run_font(r, "微软雅黑", 11, False)

para(doc, "说明：本文整理联调过程中观察到的外部 8 路显示、触发冻结、单次/连续模式、"
          "20/50/100 kHz 档位以及第 8 行混叠现象，可直接摘录进设计报告。"
          "平台为 EGO1（XC7A35T-1CSG324C，100 MHz），VGA 640×480@60，缓存 640×8。")

heading(doc, "1  结论摘要")
bullet(doc, "外部 8 路“触发后画面冻结”是单次捕获的设计行为，不是 VGA 故障。")
bullet(doc, "单次/连续模式的区别是捕获完成后是否自动重新武装，不是采样前端是否连续。")
bullet(doc, "20/50/100 kHz 对内置自测源几乎看不出区别，对固定频率外部信号区别明显。")
bullet(doc, "第 8 行在 20 kHz 档变粗、50 kHz 档最密，是 CH0（约 22.7 kHz）超过奈奎斯特频率后的混叠，属于正确的物理现象。")

heading(doc, "2  实验条件")
para(doc, "外部信号源为 Arduino Uno 的 8 位二进制计数器：每 20 µs 走一步（约 45 kHz 步进），"
          "CH0 最快（约 22.7 kHz），CH7 最慢（约 175 Hz），8 路频率成 1:2:4:8:16:32:64:128 阶梯，"
          "每 256 步（约 5.12 ms）走完 0x00~0xFF。")
para(doc, "接线：Arduino D2~D9 经 1 kΩ + 2 kΩ 分压（5 V→3.33 V），接 EGO1 J5 的连续奇数脚 "
          "15/17/19/21/23/25/27/29，对应 ext_in[0..7] = B11/E15/D15/H16/F15/H14/E17/K13；两块板必须共地。")
para(doc, "控制：S1（五向键下）切内置/外部；S2（中）切触发位置；S3/S0（左/右）移游标；"
          "S4（上）切 100k/50k/20k；SW_DIP0（丝印 SW8，U3）选单次/连续；S6 复位。"
          "S5 是 PROG/擦除配置专用键，不能作为普通 IO 使用。")

heading(doc, "3  现象一：外部 8 路触发后画面冻结")
para(doc, "现象：外部模式显示 8 行频率阶梯，约十几毫秒后画面完全静止，K3（captured）+ L1（hold）常亮；"
          "此后只有改触发字或按 S6 才会重采。")
para(doc, "原因：capture_ctrl 为单次结构。IDLE 状态 wr_en = sample_en，环形缓存自由滚写；"
          "8 路与触发字完全匹配后进入 CAPTURE，再写满 640 个样点；写满进入 DONE，wr_en = 0、captured = 1，"
          "RAM 冻结；disp_window 的 hold = captured，把显示窗口锁在 start_addr。"
          "因此“触发后冻结”是逻辑分析仪的 normal 模式，不是 VGA 不刷新。")
para(doc, "为什么外部不能像内置源那样滚动：缓存 640×8 @100 kHz = 6.4 ms，VGA 一帧 16.7 ms，"
          "一帧内缓存被覆盖约 2.6 次；disp_window 的“每 4 帧窗口 +1 点”只对内置走马灯成立"
          "（walking-1 的 mem[a] 是地址的确定函数，640 = 8×80）。外部任意信号在窗口慢移时读到的是过期快照，"
          "看起来是定格/杂讯，不是连续滚动。")

heading(doc, "4  现象二：连续模式下波形看起来一样")
para(doc, "现象：DIP0 拨到连续后，K3/L1 约 10 Hz 闪一下，但 8 路波形看起来与单次完全一样，"
          "内置走马灯几乎逐像素相同。")
table(doc, ["概念", "含义", "本设计中的表现"], [
    ["采样前端", "100 kHz 采样节拍是否一直跑", "一直连续：shift_gen/shift_en 不停，IDLE 每个采样点都写 RAM"],
    ["单次/连续采集模式", "捕获完一帧后是否自动重新武装", "DIP0 控制；连续模式下 auto_rearm 约 100 ms 后、帧首给 restart"],
    ["画面滚动", "显示窗口是否在动", "只有 captured=0 的自由滚写状态才会滚动"],
], widths=[3.2, 5.2, 7.6])
para(doc, "为什么画面一样：内置走马灯周期 8 个样点，一屏固定 16 个样点 = 2 个周期，640 = 8×80，"
          "触发字固定 → 每次捕获窗口相位完全相同，逐位相同。外部计数器 256 步一个周期，固定触发字下"
          "每次都在同一个计数值触发，窗口相位相同；CH1~CH7 基本相同，只有 CH0 可能因 100 kHz 与 45 kHz "
          "非整数比而轻微抖动。所以“连续模式波形一样”不是没刷新，而是周期信号 + 固定触发字的必然结果。")
para(doc, "如何证明连续模式工作：观察 K3/L1 周期性灭一下再亮；改变输入信号或触发字，下一帧自动更新；"
          "使用非周期源（按键、UART、PRBS/LFSR）时每帧内容才会明显不同。")

heading(doc, "5  现象三：20/50/100 kHz 档位在显示上的区别")
para(doc, "内置走马灯：源与采样时钟同源，一个周期 8 个样点，一屏固定 16 个样点 = 2 个周期。"
          "三档只是让这 16 个样点在真实时间里变长/变短：100 kHz 为 160 µs，50 kHz 为 320 µs，"
          "20 kHz 为 800 µs；像素图案仍是 2 个周期，看起来一样，唯一区别是底部文字 Fs=100/50/20kHz。"
          "这是“自测源与采样时钟同源”的结果，不是档位失效。")
para(doc, "外部固定频率信号：一屏 640 个样点，采样率越低，一屏覆盖的真实时间越长，同样频率的信号周期数越多、越密。"
          "以 1 kHz 方波为例：100 kHz 档 6.4 个周期/屏，50 kHz 档 12.8 个，20 kHz 档 32 个。"
          "前提是输入频率低于奈奎斯特频率。")
table(doc, ["档位", "采样率", "一屏时间（640 点）", "1 kHz 方波一屏周期数"], [
    ["100 kHz", "100 kHz", "6.4 ms", "6.4"],
    ["50 kHz", "50 kHz", "12.8 ms", "12.8"],
    ["20 kHz", "20 kHz", "32 ms", "32"],
], widths=[3.0, 3.0, 4.5, 5.5])
para(doc, "采样定理：f_sig < fs/2。100 kHz 档上限 50 kHz，50 kHz 档上限 25 kHz，20 kHz 档上限 10 kHz。"
          "超过上限时，采样后频率会折叠到低频（f_alias = |f_sig − k·fs|），屏幕可能变粗、变慢甚至反向。")

heading(doc, "6  现象四：第 8 行在 20 kHz 变粗、50 kHz 最密")
para(doc, "现象：外部 8 路显示时，其他 7 路满足“采样率越低越密”，但最下面第 8 行在 20 kHz 档反而比 100 kHz 档粗，"
          "50 kHz 档最密。")
para(doc, "第 8 行对应哪一路：按目前接线（J5 15→CH7 … J5 29→CH0，外部线序与 ext_in[0..7] 相反），"
          "屏幕上到下依次为 CH7、CH6、…、CH0；第 8 行（灰）是 CH0（最快，约 22.7 kHz），不是 CH7。")
table(doc, ["屏幕行（上→下）", "颜色", "ext_in", "Arduino 通道", "频率"], [
    ["第 1 行", "绿", "ext_in[0]", "CH7（最慢）", "≈175 Hz"],
    ["第 2 行", "青", "ext_in[1]", "CH6", "≈350 Hz"],
    ["…", "…", "…", "…", "…"],
    ["第 8 行", "灰", "ext_in[7]", "CH0（最快）", "≈22.7 kHz"],
], widths=[3.4, 2.0, 3.0, 4.2, 3.6])
para(doc, "为什么 20 kHz 变粗、50 kHz 最密：CH0 约 22.7 kHz 方波。100 kHz 采样下每周期约 4.4 个样点，正常；"
          "50 kHz 采样下约 2.2 个样点，跳变最密；20 kHz 采样时 22.7 kHz 已超过 10 kHz 奈奎斯特上限，"
          "折叠到约 |22.7−20| ≈ 2.7 kHz，屏幕显示为低频假象，所以反而变粗。")
table(doc, ["档位", "CH0 每周期样点数", "结果"], [
    ["100 kHz", "100k / 22.7k ≈ 4.4", "正常，密但能看出方波"],
    ["50 kHz", "50k / 22.7k ≈ 2.2", "接近奈奎斯特，边缘最挤，看起来最密"],
    ["20 kHz", "22.7k > 10k", "混叠到约 2.7 kHz，看起来变粗"],
], widths=[3.0, 5.0, 8.0])
para(doc, "另外：CH1≈11.4 kHz 在 20 kHz 档也超过 10 kHz，会混叠到约 8.6 kHz；因为混叠后仍较密，"
          "肉眼不容易察觉。CH2≈5.7 kHz 及以下都低于 10 kHz，20 kHz 档干净，所以“频率越低越密”成立。")
para(doc, "结论：第 8 行异常不是显示/档位 bug，而是 CH0 超过奈奎斯特频率后的混叠。"
          "“采样率越低越密”只在 f_sig < fs/2 时成立；超过后会出现折叠，可能变粗、变慢或反向。")
para(doc, "验证与演示：20 kHz 档看第 8 行，应是一条明显变慢的粗波（约 2.7 kHz 假低频）；"
          "第 7 行（CH1）也很密但可能已混叠；第 6 行（CH2）开始恢复正常。想干净演示三档疏密，"
          "建议用固定 1 kHz 外部方波：100k 6.4 个周期/屏、50k 12.8 个、20k 32 个，三档都低于奈奎斯特。"
          "若一定要用 Arduino 计数器演示 20 kHz，可把 STEP_US 改为约 60 µs，使 CH0≈8.3 kHz；"
          "但 CH7 会变慢，100 kHz 档一屏不足一个周期，需要权衡。")

heading(doc, "7  触发字与 strict / unstrict")
bullet(doc, "外部模式：触发字直接用拨码原值；Arduino 计数器走遍 0x00~0xFF，任意 TW 都能触发。")
bullet(doc, "内置 walking-1：只产生 8 个 one-hot 码字（0x80/0x40/…/0x01）。")
bullet(doc, "top_unstrict：非 one-hot 触发字回落 0x80，上电一定能出图。")
bullet(doc, "top_strict：只有拨码全 0 回落 0x80，其余非 one-hot 永不触发、画面一直滚。")
bullet(doc, "外部模式下 strict/unstrict 行为相同，strict 只影响内置源的非 one-hot 情况。")

heading(doc, "8  中/右触发的限制")
para(doc, "capture_ctrl 是“触发后采 640 点”，窗口起点 start_addr = 触发地址 − offset（环形）。"
          "内置 walking-1 的 640 是 8 的倍数，回绕后首尾无缝；外部任意信号在中/右模式下，"
          "窗口前半段（中 320 点、右 639 点）会被触发后的尾部数据覆盖，左边缘可能出现跳变。"
          "因此外部演示建议先用左触发（默认）；彻底解决需要改成“保留 15 点预触发、只采 625 点后触发”。")

heading(doc, "9  结论汇总")
table(doc, ["现象", "解释", "结论"], [
    ["外部触发后冻结", "单次捕获 + DONE 停写 + 窗口锁定", "正常"],
    ["连续模式画面一样", "周期源 + 固定触发字，每次窗口相位相同", "正常，看 K3/L1 闪烁"],
    ["内置源切档位画面不变", "一屏固定 16 点 = 2 个周期，源与采样时钟同源", "正常，看 Fs= 文字"],
    ["外部固定信号切档位变密", "一屏 640 点，低采样率覆盖时间更长", "正常"],
    ["第 8 行 20k 变粗、50k 最密", "CH0 22.7k 在 20k 超过奈奎斯特，混叠到 2.7k", "正常，采样定理"],
    ["8 个 LED 全亮 / VGA 全高", "外部脚悬空/未共地，读到 0xFF", "接线问题"],
    ["拨码后画面不变", "周期源 + 固定窗口相位；或拨的是 DIP 不是滑动拨码", "看 K3/L1、TW= 文字"],
], widths=[4.8, 7.4, 4.0])

heading(doc, "10  复现步骤")
for s in [
    "烧 build\\top_strict.bit 或 build\\top_unstrict.bit；",
    "接好 J5 15/17/19/21/23/25/27/29、1k/2k 分压、共地；",
    "上电默认内置源，底部应显示 TW=80 Fs=100kHz；",
    "按 S1 切外部，应显示 8 行频率阶梯，K3/L1 亮；",
    "按 S4 依次切 100k/50k/20k，观察第 8 行（CH0）的混叠；",
    "DIP0 切连续/单次，观察 K3/L1 是否周期性闪烁；",
    "用固定 1 kHz 外部方波重复第 5 步，验证三档疏密。",
]:
    bullet(doc, s)

heading(doc, "11  报告中可直接使用的段落")
para(doc, "外部 8 路与触发冻结：系统通过 J5 扩展 IO 接入外部 8 路数字信号，经两级同步后与内置 walking-1 源二选一。"
          "外部模式下，8 路信号与拨码预置的触发字逐位比较，完全匹配后采集 640 个样点（100 kHz 下 6.4 ms）"
          "并冻结缓存，VGA 显示这一帧。由于 640 点缓存时长小于 VGA 帧周期（16.7 ms），外部任意信号不采用实时滚动，"
          "而采用触发/冻结的 normal 模式；滚动显示仅用于内置周期自测源。")
para(doc, "单次/连续：单次与连续模式的差别在于捕获完成后是否自动重新武装，而不是采样时钟是否连续。"
          "连续模式下，系统在冻结约 100 ms 后于帧首自动产生 restart 脉冲，重新等待下一次触发。"
          "对于周期性测试源，固定触发字下每次捕获窗口相位相同，因此画面保持不变；"
          "通过状态灯 K3/L1 的周期性闪烁以及改变输入/触发字后画面自动更新，可验证连续模式生效。")
para(doc, "采样率与混叠：采样率档位改变的是显示时基。内置走马灯与采样时钟同源，一屏固定 16 个样点（2 个周期），"
          "因此三档画面基本一致，仅 Fs= 文字变化；外部固定频率信号则随采样率降低而在一屏内显示更多周期。"
          "外部 CH0 为约 22.7 kHz 方波：100 kHz 采样下每周期约 4.4 点，50 kHz 下约 2.2 点（最密），"
          "20 kHz 下超过 10 kHz 奈奎斯特上限，混叠到约 2.7 kHz，屏幕显示反而变粗。"
          "该现象符合采样定理，验证了系统的采样与显示链路，而非档位故障。")

doc.add_paragraph()
p = doc.add_paragraph()
r = p.add_run("附：完整参数、接线与测试记录见工作区 docs\\10-外部8路与采样显示现象说明.md。")
set_run_font(r, "宋体", 9, False)

doc.save(OUT)
print("saved:", OUT)
