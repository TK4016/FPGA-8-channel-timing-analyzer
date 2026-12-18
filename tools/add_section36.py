# -*- coding: utf-8 -*-
"""Add 3.6 发挥部分实现 to the report (covers requirement e), and update TOC."""
import os
from copy import deepcopy
from docx import Document
from docx.oxml.ns import qn

DOC = r"D:\竞赛\芯动大赛\FPGA 8 通道数字时序分析报告-改稿-2026-11-22-排版版2.docx"

doc = Document(DOC)

def find(pred):
    for p in doc.paragraphs:
        if pred(p):
            return p
    raise RuntimeError("not found")

p35_head = find(lambda p: p.style.name.startswith("Heading") and p.text.strip().startswith("3.5 光标控制"))
p_body   = find(lambda p: p.text.strip().startswith("光标控制模块复位后初始位置"))
p_four   = find(lambda p: p.text.strip().startswith("四、引脚约束"))
p_toc35  = find(lambda p: p.text.strip().startswith("3.5 光标控制与按键消抖") and "\t" in p.text)

print("template heading:", p35_head.text.strip(), "| body:", p_body.text.strip()[:20])
print("anchor:", p_four.text.strip())
print("toc:", repr(p_toc35.text))

def clone_text(src_el, text):
    el = deepcopy(src_el)
    ts = el.findall('.//' + qn('w:t'))
    if not ts:
        raise RuntimeError("no w:t")
    ts[0].text = text
    ts[0].set(qn('xml:space'), 'preserve')
    for t in ts[1:]:
        t.text = ""
    return el

TITLE = "3.6 发挥部分实现"
PARAS = [
    "本节对应赛题“发挥部分”的四项要求：2 个移位循环周期回放、20/50/100 kHz 采样率档位、"
    "VGA 文字信息、单次/连续采集模式。",
    "（1）2 个移位循环周期回放：内置 walking-1 信号每 8 个样点循环一次；渲染器 wave_render "
    "取 STEP_INT=40（每样点 40 列），一屏 16 个样点 × 40 列 = 640 列，正好 2 个完整循环。"
    "100 kHz 采样时 16 点 = 160 µs = 2×80 µs，屏幕上每路可见 2 个脉冲，相邻通道相位差 10 µs。",
    "（2）20/50/100 kHz 档位切换：clk_gear 由 S4 循环产生 sel[1:0]=0/1/2 与 fs_khz=100/50/20；"
    "shift_gen_sel 内三个 shift_gen 实例分别按 DIV_100K=1000、DIV_50K=2000、DIV_20K=5000 分频，"
    "按 sel 选出一路 shift_en 作为采样节拍。三者共用同一 100 MHz 时钟，只改使能间隔、不产生新时钟，"
    "因此没有跨时钟域问题；640 点在 100/50/20 kHz 下分别覆盖 6.4/12.8/32 ms。",
    "（3）VGA 文字信息：text_overlay 与 font_rom（16×16 点阵）在 pix_y=464 起叠加 15 个字符"
    "“TW=xx Fs=xxxkHz”；TW 取自当前触发字 trigger_word，Fs 取自 clk_gear.fs_khz，"
    "text_on 有效时覆盖 RGB 输出。改拨码或按 S4 后文字实时更新，便于现场核对当前设置。",
    "（4）单次/连续采集：auto_rearm 在 SW_DIP0（U3）=1 时进入连续模式——capture_ctrl 捕获完成"
    "（captured=1）后保持 AUTO_HOLD_CNT=10,000,000 拍（约 100 ms），随后在 frame_start 处输出 "
    "restart，采集状态机回到 IDLE 重新武装，形成“捕获—显示—再捕获”循环；SW_DIP0=0 时保持冻结，"
    "即单次模式。连续模式逐帧刷新已在 tb_top_ext 的 D 段验证。",
]

# insert 3.6 before the 四、heading
anchor = p_four._element
anchor.addprevious(clone_text(p35_head._element, TITLE))
for t in PARAS:
    anchor.addprevious(clone_text(p_body._element, t))
print("inserted 3.6:", 1 + len(PARAS), "paragraphs")

# TOC: add 3.6 line after 3.5, bump the rest +1
after = [doc.paragraphs[i] for i in range(25, 37)]
print("toc entries to bump:", len(after))

toc_clone = deepcopy(p_toc35._element)
ts = toc_clone.findall('.//' + qn('w:t'))
ts[0].text = TITLE
ts[-1].text = "10"
p_toc35._element.addnext(toc_clone)

for p in after:
    runs_t = p._element.findall('.//' + qn('w:t'))
    if len(runs_t) >= 2:
        try:
            page = int(runs_t[-1].text.strip())
        except Exception:
            continue
        runs_t[-1].text = str(page + 1)

print("new toc 3.6 page:", ts[-1].text)

TMP = DOC + ".tmp.docx"
doc.save(TMP)
print("saved temp:", TMP)

try:
    os.replace(TMP, DOC)
    print("[OK] replaced:", DOC)
except PermissionError as e:
    print("[LOCKED] temp kept:", TMP, "|", e)
