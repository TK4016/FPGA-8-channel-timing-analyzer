# -*- coding: utf-8 -*-
"""System block diagram for the 8-ch digital timing analyzer report.

Authored in a 2100x1560 logical space, rendered at 2x supersampling then
downscaled, so lines and glyph edges stay crisp.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFont

W, H = 2100, 1580
SS = 2
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "docs", "fig", "02-系统总体框图.png"))

INK   = (30, 38, 52)
SUB   = (92, 102, 122)
WHITE = (255, 255, 255)

BLUE   = ((62, 102, 168), (234, 241, 251), (210, 225, 246))
ORANGE = ((198, 136, 56), (253, 244, 230), (250, 229, 194))
GREEN  = ((74, 148, 94),  (233, 245, 237), (208, 234, 216))
PINK   = ((188, 94, 124), (251, 234, 240), (246, 212, 224))
GREY   = ((120, 128, 140), (246, 247, 249), (236, 238, 242))

REG  = r"C:\Windows\Fonts\msyh.ttc"
BOLD = r"C:\Windows\Fonts\msyhbd.ttc"


def sc(v):
    return int(round(v * SS))


def font(size, bold=False):
    return ImageFont.truetype(BOLD if bold else REG, sc(size))


F_TITLE = font(46, True)
F_SUB   = font(19)
F_PANEL = font(28, True)
F_BHEAD = font(21, True)
F_BODY  = font(18)
F_SMALL = font(14)
F_ALBL  = font(13, True)

img = Image.new("RGB", (sc(W), sc(H)), WHITE)
d = ImageDraw.Draw(img)
WARN = []


def tw(s, f):
    return d.textbbox((0, 0), s, font=f)[2]


def panel(x0, y0, x1, y1, col, title):
    b, f, h = col
    d.rounded_rectangle([sc(x0), sc(y0), sc(x1), sc(y1)], radius=sc(16),
                        fill=f, outline=b, width=sc(3))
    d.line([sc(x0 + 18), sc(y0 + 52), sc(x1 - 18), sc(y0 + 52)], fill=b, width=sc(2))
    d.text((sc(x0 + 18), sc(y0 + 10)), title, font=F_PANEL, fill=b)


def box(x0, y0, x1, y1, col, head, body, lh=24):
    b = col[0]
    d.rounded_rectangle([sc(x0), sc(y0), sc(x1), sc(y1)], radius=sc(10),
                        fill=WHITE, outline=b, width=sc(2))
    d.text((sc(x0 + 14), sc(y0 + 8)), head, font=F_BHEAD, fill=b)
    y = y0 + 34
    for ln in body:
        if tw(ln, F_BODY) > sc(x1 - x0 - 28):
            WARN.append(f"[{head}] too wide ({tw(ln, F_BODY)//SS}>{x1-x0-28}px): {ln}")
        if y + 20 > y1:
            WARN.append(f"[{head}] too tall: '{ln}'")
        d.text((sc(x0 + 14), sc(y)), ln, font=F_BODY, fill=INK)
        y += lh


def arrow(pts, color, width=2, head=11):
    spts = [(sc(x), sc(y)) for x, y in pts]
    for i in range(len(spts) - 1):
        d.line([spts[i], spts[i + 1]], fill=color, width=sc(width))
    (x0, y0), (x1, y1) = pts[-2], pts[-1]
    ang = math.atan2(y1 - y0, x1 - x0)
    sp = math.radians(23)
    p1 = (x1 - head * math.cos(ang - sp), y1 - head * math.sin(ang - sp))
    p2 = (x1 - head * math.cos(ang + sp), y1 - head * math.sin(ang + sp))
    d.polygon([(sc(x1), sc(y1)), (sc(p1[0]), sc(p1[1])), (sc(p2[0]), sc(p2[1]))], fill=color)


def lbl(x, y, s, color=(66, 86, 122)):
    d.text((sc(x), sc(y)), s, font=F_ALBL, fill=color)


DATA = (58, 88, 138)

# ------------------------------------------------------------------ title
d.text((sc(30), sc(14)), "8 通道数字时序分析装置 · 系统总体框图", font=F_TITLE, fill=INK)
d.text((sc(32), sc(82)),
       "全局：clk = 100 MHz（P17）· rst_n = S6 低有效 · pix_en 25 MHz（每 4 拍 1 个）· 单时钟域，不产生新时钟",
       font=F_SUB, fill=SUB)

# ------------------------------------------------------------------ panels
panel(30, 140, 620, 700, BLUE, "① 8 路采样")
panel(660, 140, 1300, 700, ORANGE, "③ 触发比较与捕获控制")
panel(1340, 140, 1970, 700, GREEN, "④ BRAM 波形缓存与显示窗口")
panel(30, 740, 1300, 1240, BLUE, "② VGA 时序控制与渲染")
panel(1340, 740, 1970, 1240, PINK, "⑤ 游标控制")

# ------------------------------------------------------------------ ①
box(46, 200, 590, 286, BLUE, "clk_gear 时钟档位（S4）",
    ["sel[1:0] → shift_gen_sel", "fs_khz → text_overlay"])
box(46, 306, 590, 430, BLUE, "shift_gen_sel 内置自测源",
    ["3×shift_gen：100 / 50 / 20 kHz", "8 位 walking-1 循环右移", "sig_out[7:0] · shift_en"])
box(46, 440, 340, 530, BLUE, "input_sync 外部输入",
    ["J5 ext_in[7:0]", "两级同步 → ext_sync"])
box(46, 540, 590, 686, BLUE, "src_select 源选择",
    ["S1 内置 / 外部 二选一", "S6 复位不清源选择", "din[7:0] · TW · src_pulse"])

# ------------------------------------------------------------------ ③
box(700, 200, 1268, 336, ORANGE, "trigger_word 触发字",
    ["SW[7:0] 两级同步 · one-hot 判定", "TW = sw[7:0] · tw_restart（10 ms）",
     "非 one-hot：strict 仅全 0→0x80；unstrict 全→0x80"])
box(700, 356, 1268, 452, ORANGE, "trigger_compare 逐位比较",
    ["8 位全等（XNOR + 与）", "上升沿 → trig_pulse（1 拍）"])
box(700, 472, 1268, 590, ORANGE, "capture_ctrl 采集控制",
    ["IDLE 自由滚写 → CAPTURE 采 640 点 → DONE 冻结", "wr_en · capturing · captured"])
box(700, 610, 1268, 686, ORANGE, "auto_rearm 连续模式（DIP0 = 1）",
    ["保持约 100 ms → 帧首 restart"])

# ------------------------------------------------------------------ ④
box(1380, 200, 1940, 310, GREEN, "触发位置 S2 循环（左 / 中 / 右）",
    ["offset = 0/8/15（内置）· 0/320/639（外部）", "start_addr = wr_addr − offset（mod 640）"])
box(1380, 320, 1940, 500, GREEN, "wave_ram 波形缓存 640×8",
    ["简单双口 BRAM · 1 写 2 读", "环形写 · 同步读（隔 2 拍）",
     "wr_addr · rd_addr / rd_data", "rd_addr2 / cur_data（游标读口）"])
box(1380, 510, 1940, 686, GREEN, "disp_window 显示窗口",
    ["帧首锁存 disp_base；hold 时锁定", "自由时每 4 帧滚 1 点（防撕裂）",
     "frame_start → start_addr → disp_base"])

# ------------------------------------------------------------------ ②
box(50, 795, 420, 935, BLUE, "vga_timing 时序",
    ["800×525 计数", "640×480 @ 60 Hz", "HS / VS · pix_x / pix_y", "disp_en · frame_start"])
box(50, 945, 420, 1065, BLUE, "text_overlay 文字叠加",
    ["font_rom 16×16 点阵", "TW=xx · Fs=xxxkHz", "text_on 时覆盖 rgb"])
box(470, 795, 820, 905, BLUE, "wave_render 内置",
    ["STEP=40 · NSAMP=16", "16 样点 = 2 个移位周期", "8 行不重叠 + 游标/触发线"])
box(470, 915, 820, 1055, BLUE, "wave_render_x 外部",
    ["STEP=1 · NSAMP=640", "640 点全显示", "8 行不重叠 + 游标/触发线"])
box(470, 1065, 820, 1175, BLUE, "2:1 mux",
    ["use_ext 选择", "rgb_int / rgb_ext → rgb"])

# ------------------------------------------------------------------ ⑤
box(1380, 795, 1940, 905, PINK, "按键 S0~S4 消抖 10 ms",
    ["S3 左移 / S0 右移", "长按 400 ms 连发（每 4 ms）"])
box(1380, 915, 1940, 1010, PINK, "cursor_ctrl 游标位置",
    ["0~639 · 到头停 · 不溢出", "cursor_x[9:0]"])
box(1380, 1020, 1940, 1200, PINK, "游标取样（wave_ram 第二读口）",
    ["cursor_samp = cursor_x ÷40（内置）/ ×1（外部）",
     "rd_addr2 = disp_base + cursor_samp", "cur_data → LD0~LD7"])

# ------------------------------------------------------------------ bottom
panel(30, 1290, 620, 1540, GREY, "图例与说明")
d.text((sc(48), sc(1352)), "蓝：采样 / 显示", font=F_BODY, fill=INK)
d.text((sc(300), sc(1352)), "橙：触发 / 捕获", font=F_BODY, fill=INK)
d.text((sc(48), sc(1382)), "绿：缓存 / 窗口", font=F_BODY, fill=INK)
d.text((sc(300), sc(1382)), "粉：游标 / 按键", font=F_BODY, fill=INK)
d.text((sc(48), sc(1414)), "100 MHz 单时钟域，pix_en 每 4 拍", font=F_SMALL, fill=SUB)
d.text((sc(48), sc(1442)), "S5 = PROG 禁用；S6 复位不清源选择", font=F_SMALL, fill=SUB)
d.text((sc(48), sc(1470)), "箭头方向即数据流向，信号名见各模块端口", font=F_SMALL, fill=SUB)

panel(660, 1290, 1000, 1540, GREY, "VGA 接口")
d.text((sc(678), sc(1352)), "R/G/B 各 4 位（12 位）", font=F_BODY, fill=INK)
d.text((sc(678), sc(1382)), "HS / VS", font=F_BODY, fill=INK)
d.text((sc(678), sc(1412)), "640×480 @ 60 Hz", font=F_BODY, fill=INK)

panel(1040, 1290, 1970, 1540, GREY, "LED 输出")
d.text((sc(1058), sc(1352)), "LD0~LD7：游标处 8 路实时电平（cur_data）", font=F_BODY, fill=INK)
d.text((sc(1058), sc(1382)), "D13 / D14 / D15：capturing / captured / hold", font=F_BODY, fill=INK)

# ------------------------------------------------------------------ arrows
# ① internal
arrow([(318, 286), (318, 306)], BLUE[0])
arrow([(460, 430), (460, 540)], BLUE[0])
lbl(468, 470, "sig_out")
arrow([(193, 530), (193, 540)], BLUE[0])

# ③ internal
arrow([(984, 336), (984, 356)], ORANGE[0])
lbl(992, 340, "TW")
arrow([(984, 452), (984, 472)], ORANGE[0])
lbl(992, 456, "trig_pulse")
arrow([(1180, 610), (1180, 590)], ORANGE[0])
lbl(1188, 592, "restart")

# ① -> ③
arrow([(590, 560), (700, 560)], DATA)

# ③ -> ④
arrow([(1268, 490), (1380, 490)], DATA)
lbl(1305, 464, "wr_*")
arrow([(1268, 560), (1380, 560)], DATA)
lbl(1305, 534, "hold")

# ④ -> ②  (read port into the renderers)
arrow([(1380, 400), (1350, 400), (1350, 720), (1150, 720), (1150, 860), (820, 860)], DATA)
lbl(900, 700, "rd_addr / rd_data")

# ⑤ -> ②  (cursor column)
arrow([(1340, 960), (820, 960)], DATA)
lbl(1236, 934, "cursor_x")

# ④ -> ⑤  (cursor sample on port 2)
arrow([(1600, 700), (1600, 740)], DATA)
lbl(1612, 702, "rd_addr2 / cur_data")

# ② internal
arrow([(420, 860), (470, 860)], BLUE[0])
arrow([(420, 1000), (470, 1000)], BLUE[0])
arrow([(420, 1060), (450, 1060), (450, 1120), (470, 1120)], BLUE[0])
arrow([(645, 1055), (645, 1065)], BLUE[0])
arrow([(820, 895), (860, 895), (860, 1120), (820, 1120)], BLUE[0])
lbl(866, 876, "rgb_int")

# ② -> VGA
arrow([(645, 1175), (645, 1265), (830, 1265), (830, 1290)], DATA)
lbl(700, 1242, "rgb / HS / VS")

# ⑤ -> LED
arrow([(1600, 1240), (1600, 1290)], DATA)
lbl(1612, 1252, "cur_data")

# ------------------------------------------------------------------ finish
img = img.resize((W, H), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, "PNG")
print("saved:", OUT, img.size)
if WARN:
    print("\n=== WARNINGS ===")
    for w in WARN:
        print(" !", w)
else:
    print("no warnings")
