# -*- coding: utf-8 -*-
"""
make_figures.py -- 生成讲解/报告用的插图（纯 Pillow，无需 matplotlib）

输出到 docs/fig/：
  01_system_block.png      系统框图
  02_capture_timeline.png  捕获过程与写指针（为什么触发点无 ±1 偏差）
  03_trigger_modes.png     三种触发位置（左/中/右）与 start_addr
  04_vga_mapping.png       VGA 坐标映射与像素画法
  05_clock_domain.png      时钟/使能域（100MHz + shift_en + pix_en）

用法：python tools\make_figures.py
依赖：Pillow；中文字体用 Windows 自带 msyh.ttc
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "docs", "fig"))
os.makedirs(OUT, exist_ok=True)

# 所有坐标按最终像素写，内部按 S 倍绘制再缩小 -> 抗锯齿
S = 2
FONT = r"C:\Windows\Fonts\msyh.ttc"
FONTB = r"C:\Windows\Fonts\msyhbd.ttc"
MONO = r"C:\Windows\Fonts\consola.ttf"

INK = (26, 26, 26)
GREY = (90, 96, 106)
LIGHT = (245, 247, 250)

_font_cache = {}


def f(size, bold=False, mono=False):
    key = (size, bold, mono)
    if key not in _font_cache:
        path = MONO if mono else (FONTB if bold else FONT)
        _font_cache[key] = ImageFont.truetype(path, int(size * S))
    return _font_cache[key]


def canvas(w, h, bg=(255, 255, 255)):
    img = Image.new("RGB", (w * S, h * S), bg)
    return img, ImageDraw.Draw(img)


def save(img, w, h, name):
    img = img.resize((w, h), Image.LANCZOS)
    p = os.path.join(OUT, name)
    img.save(p, "PNG")
    print("wrote", p)


def box(d, x, y, w, h, title, sub=None, fill=(232, 241, 251), line=(47, 128, 237),
        tsize=16, ssize=12, radius=10, lw=2, tcolor=INK):
    d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S],
                        radius=radius * S, fill=fill, outline=line, width=lw * S)
    if sub:
        d.text(((x + w / 2) * S, (y + h * 0.38) * S), title, font=f(tsize, True),
               fill=tcolor, anchor="mm")
        d.text(((x + w / 2) * S, (y + h * 0.70) * S), sub, font=f(ssize),
               fill=GREY, anchor="mm")
    else:
        d.text(((x + w / 2) * S, (y + h / 2) * S), title, font=f(tsize, True),
               fill=tcolor, anchor="mm")


def label(d, x, y, text, size=12, color=GREY, anchor="lm", bold=False, mono=False):
    d.text((x * S, y * S), text, font=f(size, bold, mono), fill=color, anchor=anchor)


def head(d, x, y, ang, size=8, color=(60, 66, 76)):
    """三角箭头，ang 为方向角度(度)：0=向右, 90=向下, 180=向左, 270=向上"""
    import math
    a = math.radians(ang)
    L = size
    pts = [(0, 0), (-L, L * 0.55), (-L, -L * 0.55)]
    p2 = []
    for px, py in pts:
        rx = px * math.cos(a) - py * math.sin(a)
        ry = px * math.sin(a) + py * math.cos(a)
        p2.append(((x + rx) * S, (y + ry) * S))
    d.polygon(p2, fill=color)


def arrow(d, pts, color=(60, 66, 76), lw=2, dash=False, head_size=9):
    import math
    p = [(x * S, y * S) for x, y in pts]
    if dash:
        for i in range(len(p) - 1):
            x1, y1 = p[i]
            x2, y2 = p[i + 1]
            dist = math.hypot(x2 - x1, y2 - y1)
            n = max(1, int(dist / (12 * S)))
            for k in range(n):
                t0 = k / n
                t1 = (k + 0.55) / n
                d.line([x1 + (x2 - x1) * t0, y1 + (y2 - y1) * t0,
                        x1 + (x2 - x1) * t1, y1 + (y2 - y1) * t1],
                       fill=color, width=lw * S)
    else:
        d.line(p, fill=color, width=lw * S, joint="curve")
    x1, y1 = pts[-2]
    x2, y2 = pts[-1]
    ang = math.degrees(math.atan2(y2 - y1, x2 - x1))
    head(d, x2, y2, ang, size=head_size, color=color)


def dash_round_rect(d, x, y, w, h, color=(150, 156, 166), lw=2, radius=12, seg=10):
    # Pillow 无虚线矩形，手工按四条边画
    import math

    def dl(p1, p2):
        x1, y1 = p1
        x2, y2 = p2
        dist = math.hypot(x2 - x1, y2 - y1)
        n = max(1, int(dist / (seg * S)))
        for k in range(n):
            t0, t1 = k / n, (k + 0.55) / n
            d.line([x1 + (x2 - x1) * t0, y1 + (y2 - y1) * t0,
                    x1 + (x2 - x1) * t1, y1 + (y2 - y1) * t1], fill=color, width=lw * S)

    dl((x + radius, y), (x + w - radius, y))
    dl((x + radius, y + h), (x + w - radius, y + h))
    dl((x, y + radius), (x, y + h - radius))
    dl((x + w, y + radius), (x + w, y + h - radius))


# =====================================================================
# 图 1：系统框图
# =====================================================================
def fig_block():
    W, H = 1900, 1200
    img, d = canvas(W, H)

    label(d, 950, 40, "8 通道数字时序分析装置 · 系统框图", 30, INK, "mm", bold=True)
    label(d, 950, 80, "EGO1 / XC7A35T-1CSG324C / 100 MHz 单时钟域 / VGA 640×480@60", 15, GREY, "mm")

    # 拨码
    box(d, 560, 96, 240, 46, "拨码开关 sw[7:0] = 触发字 TW", None,
        fill=(255, 244, 229), line=(242, 153, 74), tsize=14)
    arrow(d, [(680, 142), (680, 215)])
    label(d, 692, 170, "TW[7:0]", 12, GREY)

    # 数据通路虚线框
    dash_round_rect(d, 50, 176, 1420, 196, color=(120, 130, 145), lw=2)
    label(d, 66, 160, "① 采集数据通路  top_shift_ram（内部 4 个子模块 + BRAM）", 14,
          (60, 80, 110), "lb", bold=True)

    Y, BH = 215, 105
    box(d, 75, Y, 260, BH, "shift_gen", "100kHz 移位节拍 + walking-1")
    box(d, 435, Y, 260, BH, "trigger_compare", "8 位全等比较 + 上升沿单脉冲")
    box(d, 795, Y, 260, BH, "capture_ctrl", "IDLE / CAPTURE / DONE 状态机")
    box(d, 1155, Y, 260, BH, "wave_ram  640×8", "环形缓存，1 写 2 同步读",
        fill=(255, 244, 229), line=(242, 153, 74))

    arrow(d, [(335, 267), (435, 267)])
    arrow(d, [(695, 267), (795, 267)])
    arrow(d, [(1055, 267), (1155, 267)])
    label(d, 385, 250, "sig_out[7:0]", 11, GREY, "mm")
    label(d, 745, 250, "trig_pulse", 11, GREY, "mm")
    label(d, 1105, 250, "wr_en / wr_data", 11, GREY, "mm")

    # shift_en 绕行到 capture_ctrl.sample_en
    arrow(d, [(205, 320), (205, 352), (925, 352), (925, 320)])
    label(d, 565, 342, "shift_en（100kHz 采样使能）→ capture_ctrl.sample_en", 12, (47, 128, 237), "mm")

    # 第二行：显示
    label(d, 66, 432, "② 显示通路", 14, (30, 110, 70), "lm", bold=True)
    Y2, BH2 = 460, 105
    box(d, 75, Y2, 260, BH2, "vga_timing", "640×480@60，pix_en 每 4 拍一个",
        fill=(234, 247, 239), line=(39, 174, 96))
    box(d, 435, Y2, 300, BH2, "wave_render", "坐标映射 / 画 8 路波形 / 游标 / 触发线",
        fill=(234, 247, 239), line=(39, 174, 96))
    box(d, 795, Y2, 260, BH2, "VGA 输出", "rgb[11:0] + hsync / vsync",
        fill=(253, 236, 236), line=(235, 87, 87))
    box(d, 1155, Y2, 260, BH2, "LED 输出", "8 个游标电平灯 + 3 个状态灯",
        fill=(253, 236, 236), line=(235, 87, 87))

    arrow(d, [(335, 512), (435, 512)])
    label(d, 385, 534, "pix_en / x / y", 11, GREY, "mm")
    arrow(d, [(735, 512), (795, 512)])
    label(d, 765, 494, "rgb", 11, GREY, "mm")

    # start_addr / trig_px / hold
    arrow(d, [(520, 372), (520, 412), (560, 412), (560, 460)])
    label(d, 592, 404, "start_addr / trig_px / hold", 12, GREY, "lb")
    # rd_data_render
    arrow(d, [(1250, 320), (1250, 392), (700, 392), (700, 460)])
    label(d, 930, 384, "rd_data_render[7:0]（同步读，晚 1 拍）", 12, GREY, "mb")
    # cur_data -> LED
    arrow(d, [(1350, 320), (1350, 460)])
    label(d, 1362, 400, "cur_data[7:0]", 12, GREY)

    # 第三行：按键/游标
    label(d, 66, 650, "③ 交互与游标", 14, (100, 60, 150), "lm", bold=True)
    Y3, BH3 = 680, 105
    box(d, 75, Y3, 260, BH3, "按键 S2 / S3 / S0", "按下 = 1（高有效）",
        fill=(243, 234, 251), line=(155, 81, 224))
    box(d, 435, Y3, 300, BH3, "key_debounce ×3", "2 级同步 + 10ms 稳定计数",
        fill=(243, 234, 251), line=(155, 81, 224))
    box(d, 795, Y3, 260, BH3, "cursor_ctrl", "0~639，到头停，不绕回",
        fill=(243, 234, 251), line=(155, 81, 224))
    box(d, 1155, Y3, 260, BH3, "时钟 / 复位", "P17 100MHz；S6/P15 低有效",
        fill=(240, 240, 244), line=(140, 146, 156))

    arrow(d, [(335, 732), (435, 732)])
    label(d, 385, 714, "3 路原始键", 11, GREY, "mm")
    arrow(d, [(735, 732), (795, 732)])
    label(d, 765, 714, "left / right", 11, GREY, "mm")
    # 模式脉冲绕行
    arrow(d, [(435, 700), (400, 700), (400, 372)], color=(155, 81, 224))
    label(d, 410, 672, "mode_pulse", 11, (155, 81, 224), "lb")
    # cursor_x 上行
    arrow(d, [(925, 680), (925, 620), (700, 620), (700, 565)])
    label(d, 760, 610, "cursor_x[9:0]", 11, GREY)

    # 底部长条：设计要点
    d.rounded_rectangle([50 * S, 850 * S, 1850 * S, 1140 * S], radius=12 * S,
                        fill=(247, 249, 252), outline=(205, 211, 220), width=2 * S)
    label(d, 75, 875, "设计要点（报告里可以直接抄这 5 条当“方案论证”）", 15, INK, "lm", bold=True)
    pts = [
        "1. 全工程只有一个 100MHz 时钟：100kHz 采样节拍 shift_en、25MHz 像素节拍 pix_en 都只做“使能”，不做派生时钟，避免 CDC 与时钟树问题。",
        "2. 采样率 100kHz（DIV=1000）；环形缓存 640 点 = 6.4ms = 80 个移位周期；一屏显示 16 点（STEP=40）= 2 个移位周期。",
        "3. 触发点 = 写指针 wr_addr − 偏移 offset（模 640 环形）：采满 640 点后 wr_addr 正好回到触发样点，所以触发值精确落在 0 / 320 / 639 列，没有 ±1 样点偏差。",
        "4. BRAM 用同步读口（地址进、下一拍数据出）：渲染端做 1 拍流水线对齐；游标读口独立取数送 8 个 LED。",
        "5. 按键先做 2 级同步再消抖（10ms），只在“松开→按下”的稳定沿出 1 拍脉冲，按住不重复触发。",
    ]
    for i, t in enumerate(pts):
        label(d, 75, 915 + i * 42, t, 13, (45, 50, 60), "lm")

    save(img, W, H, "01_system_block.png")


# =====================================================================
# 图 2：捕获过程 + 写指针
# =====================================================================
def fig_capture():
    W, H = 1500, 760
    img, d = canvas(W, H)
    label(d, 750, 38, "一次触发捕获的全过程（为什么触发点没有 ±1 样点偏差）", 24, INK, "mm", bold=True)

    x0, x1 = 90, 1410
    trig_x = 430
    done_x = 1150
    # 阶段条
    d.rounded_rectangle([x0 * S, 110 * S, trig_x * S, 190 * S], radius=8 * S,
                        fill=(232, 241, 251), outline=(47, 128, 237), width=2 * S)
    d.rounded_rectangle([trig_x * S, 110 * S, done_x * S, 190 * S], radius=8 * S,
                        fill=(234, 247, 239), outline=(39, 174, 96), width=2 * S)
    d.rounded_rectangle([done_x * S, 110 * S, x1 * S, 190 * S], radius=8 * S,
                        fill=(253, 236, 236), outline=(235, 87, 87), width=2 * S)
    label(d, (x0 + trig_x) / 2, 140, "IDLE：自由滚写", 17, INK, "mm", bold=True)
    label(d, (x0 + trig_x) / 2, 170, "旧数据不断被覆盖", 12, GREY, "mm")
    label(d, (trig_x + done_x) / 2, 140, "CAPTURE：再写满 640 个样点", 17, INK, "mm", bold=True)
    label(d, (trig_x + done_x) / 2, 170, "640 × 10µs = 6.4ms", 12, GREY, "mm")
    label(d, (done_x + x1) / 2, 140, "DONE：冻结", 17, INK, "mm", bold=True)
    label(d, (done_x + x1) / 2, 170, "wr_en=0，RAM 锁死", 12, GREY, "mm")

    # 触发线
    d.line([trig_x * S, 100 * S, trig_x * S, 620 * S], fill=(235, 87, 87), width=2 * S)
    label(d, trig_x + 10, 104, "触发样点 A：sig_out == TW", 13, (200, 60, 60), "lb", bold=True)

    # 写指针折线：一个锯齿周期 = 640 个样点 = 720px，正好等于 CAPTURE 段长度
    label(d, 90, 242, "wr_addr（0~639 环形，每写 1 个样点 +1）", 13, INK, "lb", bold=True)
    top_y, bot_y = 290, 560
    per = done_x - trig_x
    pts = []
    for x in range(90, 1411, 2):
        v = ((x - 90) % per) / per
        pts.append((x, bot_y - v * (bot_y - top_y)))
    d.line([(x * S, y * S) for x, y in pts], fill=(47, 128, 237), width=3 * S)

    label(d, 90 + per + 10, 302, "写满 640 自动回 0", 11, GREY, "lm")
    label(d, 95, top_y, "639", 11, GREY, "rm")
    label(d, 95, bot_y, "0", 11, GREY, "rm")
    label(d, 700, 262, "IDLE 阶段写指针也在动：旧数据被新数据盖掉", 12, GREY, "mm")

    # 触发点与结束点在同一地址 A：一条水平虚线贯穿
    vA = ((trig_x - 90) % per) / per
    yA = bot_y - vA * (bot_y - top_y)
    d.line([trig_x * S, yA * S, done_x * S, yA * S], fill=(150, 156, 166), width=1 * S)
    for (xx, cc) in ((trig_x, (235, 87, 87)), (done_x, (39, 174, 96))):
        d.ellipse([xx * S - 6 * S, yA * S - 6 * S, xx * S + 6 * S, yA * S + 6 * S], fill=cc)
    label(d, trig_x - 10, yA - 8, "wr_addr = A（触发样点刚写入）", 12, (200, 60, 60), "rb")
    label(d, done_x + 12, yA + 40, "写完第 640 点，wr_addr 回到 A", 13, (30, 130, 70), "lb", bold=True)
    label(d, done_x + 12, yA + 64, "→ start_addr = A − offset（取模 640）", 13, INK, "lb")

    # 下方：三个关键推论
    d.rounded_rectangle([90 * S, 640 * S, 1410 * S, 715 * S], radius=10 * S,
                        fill=(247, 249, 252), outline=(205, 211, 220), width=2 * S)
    label(d, 110, 665,
          "推论：① 触发样点一定在缓存里，且位置只由 offset 决定；② 改 offset 只改“窗口起点”，不改数据；",
          13, (45, 50, 60), "lm")
    label(d, 110, 692,
          "③ 触发值所落的屏幕列 = trig_px = offset = 0 / 320 / 639，与写指针当前值无关。",
          13, (45, 50, 60), "lm")

    save(img, W, H, "02_capture_timeline.png")


# =====================================================================
# 图 3：三种触发位置
# =====================================================================
def fig_modes():
    W, H = 1500, 720
    img, d = canvas(W, H)
    label(d, 750, 38, "三种触发位置：同一份缓存，只改“窗口起点”", 24, INK, "mm", bold=True)
    label(d, 750, 74, "屏幕一行 640 列对应缓存 640 个样点（STEP=40 时一屏只有 16 个样点，这里按样点画）",
          13, GREY, "mm")

    x0, x1 = 250, 1250
    rows = [
        ("左对齐（触发开始跟踪）", 0, "start_addr = A", "trig_px = 0"),
        ("居中（中心触发）", 320, "start_addr = A − 320（模 640）", "trig_px = 320"),
        ("右对齐（触发终止跟踪）", 639, "start_addr = A − 639（模 640）", "trig_px = 639"),
    ]
    for i, (name, tx, s1, s2) in enumerate(rows):
        y = 130 + i * 185
        label(d, x0 - 20, y + 26, name, 16, INK, "rm", bold=True)
        label(d, x0 - 20, y + 52, s1, 11, GREY, "rm")
        label(d, x0 - 20, y + 70, s2, 11, (200, 60, 60), "rm")

        # 窗口条
        d.rounded_rectangle([x0 * S, y * S, x1 * S, (y + 52) * S], radius=6 * S,
                            fill=(232, 241, 251), outline=(47, 128, 237), width=2 * S)
        # 样点网格（每 50 列一个刻度，象征性）
        for k in range(1, 10):
            xx = x0 + (x1 - x0) * k / 10
            d.line([xx * S, y * S, xx * S, (y + 52) * S], fill=(210, 222, 240), width=1 * S)
        # 触发线
        txp = x0 + (x1 - x0) * tx / 639
        d.line([txp * S, (y - 8) * S, txp * S, (y + 60) * S], fill=(235, 87, 87), width=3 * S)
        label(d, txp, y - 14, f"列 {tx}", 12, (200, 60, 60), "mb", bold=True)
        # 标注：窗口覆盖的是缓存哪一段
        label(d, x0 + 8, y + 70, "窗口第 0 个样点", 10, GREY, "lm")
        label(d, x1 - 8, y + 70, "窗口第 639 个样点", 10, GREY, "rm")

        # 触发样点 A 的标注（靠边时换方向，避免出界）
        if tx <= 320:
            label(d, txp + 10, y + 40, "触发样点 A", 12, (200, 60, 60), "lb", bold=True)
        else:
            label(d, txp - 10, y + 40, "触发样点 A", 12, (200, 60, 60), "rb", bold=True)

    d.rounded_rectangle([90 * S, 610 * S, 1410 * S, 690 * S], radius=10 * S,
                        fill=(255, 250, 240), outline=(242, 153, 74), width=2 * S)
    label(d, 110, 636, "按键 S2（中间键）循环切换：左 → 中 → 右 → 左 ……；每按一次 mode_pulse 一个单拍脉冲，",
          13, (45, 50, 60), "lm")
    label(d, 110, 664, "trig_mode 加 1（0→1→2→0），start_addr 与 trig_px 同拍更新；显示窗口随之平移，缓存内容不变。",
          13, (45, 50, 60), "lm")
    save(img, W, H, "03_trigger_modes.png")


# =====================================================================
# 图 4：VGA 坐标映射
# =====================================================================
def fig_vga():
    W, H = 1500, 900
    img, d = canvas(W, H)
    label(d, 750, 36, "VGA 坐标映射：从 (pix_x, pix_y) 到“第几通道、第几个样点、电平是多少”", 22, INK, "mm", bold=True)

    # 左：整屏
    sx, sy, sw_, sh = 70, 90, 480, 360
    d.rectangle([sx * S, sy * S, (sx + sw_) * S, (sy + sh) * S], fill=(10, 10, 14),
                outline=(60, 60, 70), width=2 * S)
    band = sh / 8
    colors = [(0, 240, 0), (0, 240, 240), (240, 240, 0), (240, 0, 240),
              (240, 60, 60), (60, 100, 255), (0, 200, 200), (150, 150, 150)]
    for i in range(8):
        yb = sy + i * band
        d.line([sx * S, yb * S, (sx + sw_) * S, yb * S], fill=(45, 45, 55), width=1 * S)
        label(d, sx - 12, yb + band / 2, f"CH{i}", 11, (70, 76, 86), "rm", mono=True)
        # 画个方波：每 40 列一个样点
        hi = yb + 10
        lo = yb + 34
        pts = []
        for k in range(12):
            xa = sx + k * 40
            xb = xa + 40
            lvl = (k + i) % 3 != 0
            yy = hi if lvl else lo
            if pts:
                pts.append((xa * S, yy * S))
            else:
                pts.append((xa * S, yy * S))
            pts.append((xb * S, yy * S))
        d.line(pts, fill=colors[i], width=2 * S)
    # 游标白线 + 触发橙线
    cx = sx + 13.5 * 40
    d.line([cx * S, sy * S, cx * S, (sy + sh) * S], fill=(255, 255, 255), width=2 * S)
    tx = sx + 5 * 40
    d.line([tx * S, sy * S, tx * S, (sy + sh) * S], fill=(255, 136, 0), width=2 * S)

    label(d, sx + sw_ / 2, sy + sh + 26, "640 × 480 可视区（8 个通道，每通道 60 行）", 12, GREY, "mm")
    label(d, sx, sy + sh + 52, "白竖线 = 游标 cursor_x；橙竖线 = 触发 trig_px；彩色线 = 8 路波形", 11, GREY, "lm")

    # 右：一个通道放大
    zx, zy, zw, zh = 700, 130, 620, 180
    label(d, zx, zy - 22, "放大一个通道（60 行高）：", 13, INK, "lb", bold=True)
    d.rectangle([zx * S, zy * S, (zx + zw) * S, (zy + zh) * S], fill=(10, 10, 14),
                outline=(60, 60, 70), width=2 * S)
    # 3 个样点，每样点 206 px
    step = zw / 3
    hi_y = zy + 40
    lo_y = zy + 130
    d.line([zx * S, hi_y * S, (zx + zw) * S, hi_y * S], fill=(80, 160, 255), width=1 * S)
    d.line([zx * S, lo_y * S, (zx + zw) * S, lo_y * S], fill=(80, 160, 255), width=1 * S)
    # 波形：高 高 低
    lv = [1, 1, 0]
    for k in range(3):
        xa = zx + k * step
        xb = xa + step
        yy = hi_y if lv[k] else lo_y
        d.line([xa * S, yy * S, xb * S, yy * S], fill=(0, 230, 90), width=3 * S)
        if k > 0 and lv[k] != lv[k - 1]:
            d.line([xa * S, hi_y * S, xa * S, lo_y * S], fill=(0, 230, 90), width=3 * S)
        d.line([xb * S, zy * S, xb * S, (zy + zh) * S], fill=(70, 70, 80), width=1 * S)
        label(d, (xa + xb) / 2, zy + zh - 12, f"样点 {k}", 11, (200, 205, 215), "mm")
        label(d, (xa + xb) / 2, zy + 14, "40 列", 11, (140, 150, 165), "mm")

    label(d, zx - 8, hi_y, "row=12（HI_OFF）", 10, (140, 200, 255), "rm")
    label(d, zx - 8, lo_y, "row=42（LO_OFF）", 10, (140, 200, 255), "rm")
    label(d, zx + 2 * step - 8, (hi_y + lo_y) / 2, "跳变竖线：\n只在样点边界\n画 1 列", 10,
          (0, 230, 90), "rm")

    # 公式区
    d.rounded_rectangle([70 * S, 560 * S, 1430 * S, 855 * S], radius=12 * S,
                        fill=(247, 249, 252), outline=(205, 211, 220), width=2 * S)
    label(d, 95, 586, "逐像素（pix_en 节拍）算 4 件事：", 14, INK, "lm", bold=True)
    lines = [
        ("ch  = pix_y / 60", "通道号 0~7；row = pix_y − ch×60 → 通道内行号 0~59"),
        ("lvl = rd_data[ch_d]", "这一列要画的电平（8 位里取第 ch 位）"),
        ("rd_addr = start_addr + sidx", "sidx = 0~15，像素列 x 每走 40 列加 1；≥640 要减 640 回绕"),
        ("画：row==12 且 lvl=1 → 高线；row==42 且 lvl=0 → 低线", "中间的竖线只在“样点边界”那一列画，所以跳变是 1 像素宽"),
    ]
    for i, (a, b) in enumerate(lines):
        label(d, 100, 620 + i * 40, a, 12, (20, 90, 170), "lm", mono=(i < 3))
        label(d, 560, 620 + i * 40, b, 12, (45, 50, 60), "lm")
    label(d, 100, 800, "优先级：游标白线 > 触发橙线 > 电平横线 > 跳变竖线（见 wave_render 的 if-else 链）；其余像素画黑。",
          13, (45, 50, 60), "lm")
    label(d, 100, 828, "注意：BRAM 同步读晚 1 拍，所以 x_d / row_d / ch_d / sub_d 都要跟着打 1 拍，且必须每个时钟都打（不能拿 pix_en 门控）。",
          13, (200, 60, 60), "lm")

    save(img, W, H, "04_vga_mapping.png")


# =====================================================================
# 图 5：时钟/使能域
# =====================================================================
def fig_clock():
    W, H = 1400, 500
    img, d = canvas(W, H)
    label(d, 700, 34, "只有一个时钟：100MHz 主时钟 + 两种“使能节拍”", 22, INK, "mm", bold=True)

    x0 = 110
    per = 80
    ncyc = 12

    # ---- clk ----
    y = 110
    label(d, x0 - 10, y - 26, "clk（P17，100MHz，周期 10ns）", 12, INK, "lb", bold=True)
    pts = []
    for i in range(ncyc):
        xa = x0 + i * per
        pts += [(xa, y + 44), (xa + per / 2, y + 44), (xa + per / 2, y), (xa + per, y)]
    d.line([(p[0] * S, p[1] * S) for p in pts], fill=(47, 128, 237), width=2 * S)
    # 每 4 拍的分组虚线
    for i in range(0, ncyc + 1, 4):
        xg = x0 + i * per
        d.line([xg * S, (y - 12) * S, xg * S, (y + 50) * S], fill=(200, 206, 216), width=1 * S)

    # ---- pix_en ----
    y2 = 210
    label(d, x0 - 10, y2 - 26, "pix_en（每 4 拍 1 个 = 25MHz 像素节拍）", 12, (200, 120, 0), "lb", bold=True)
    d.line([x0 * S, (y2 + 28) * S, (x0 + ncyc * per) * S, (y2 + 28) * S], fill=(242, 153, 74), width=2 * S)
    for i in range(3, ncyc, 4):
        xa = x0 + i * per + per / 2
        d.line([xa * S, (y2 + 28) * S, xa * S, y2 * S, (xa + 10) * S, y2 * S, (xa + 10) * S, (y2 + 28) * S],
               fill=(242, 153, 74), width=2 * S)

    # ---- shift_en（压缩示意）----
    y3 = 302
    label(d, x0 - 10, y3 - 26, "shift_en（每 1000 拍 1 个 = 100kHz 采样节拍）", 12, (30, 130, 70), "lb", bold=True)
    xr = x0 + ncyc * per
    d.line([x0 * S, (y3 + 26) * S, xr * S, (y3 + 26) * S], fill=(39, 174, 96), width=2 * S)
    for xa in (x0 + 20, xr - 30):
        d.line([xa * S, (y3 + 26) * S, xa * S, y3 * S, (xa + 10) * S, y3 * S, (xa + 10) * S, (y3 + 26) * S],
               fill=(39, 174, 96), width=2 * S)
    label(d, (x0 + xr) / 2, y3 - 4, "← 中间省略 1000 个 clk = 10µs（时间轴压缩）→", 11, GREY, "mm")

    d.rounded_rectangle([80 * S, 390 * S, 1320 * S, 485 * S], radius=10 * S,
                        fill=(255, 250, 240), outline=(242, 153, 74), width=2 * S)
    label(d, 100, 415,
          "规则：分频只做“使能”（if (pix_en) ...），绝不写 always @(posedge clk_25m)。",
          13, (45, 50, 60), "lm")
    label(d, 100, 442,
          "做法：pix_en 就是把 div_cnt 数 0,1,2,3 循环，=3 的那一拍当使能；shift_en 同理（数 0~999）。",
          13, (45, 50, 60), "lm")
    label(d, 100, 469,
          "全工程只有 clk 一个时钟（没有 MMCM/PLL），所以没有跨时钟域问题；代价是每个像素要占 4 个时钟来处理。",
          13, (45, 50, 60), "lm")

    save(img, W, H, "05_clock_domain.png")


if __name__ == "__main__":
    fig_block()
    fig_capture()
    fig_modes()
    fig_vga()
    fig_clock()
    print("done")
