# -*- coding: utf-8 -*-
"""Generate the system block diagram for the 8-channel timing analyzer report.

Layout is authored at 1900x1360 logical pixels and rendered at 2x, then
downsampled with LANCZOS for crisp print output.
"""
from __future__ import annotations

import math
import os
from PIL import Image, ImageDraw, ImageFont

S = 2
W, H = 1900, 1360

FONT_DIR = r"C:\Windows\Fonts"
F_REG = os.path.join(FONT_DIR, "msyh.ttc")
F_BOLD = os.path.join(FONT_DIR, "msyhbd.ttc")

# palette
INK = (30, 41, 54)
MUTED = (84, 96, 110)
LABEL = (72, 84, 98)
FRAME = (158, 165, 174)
WHITE = (255, 255, 255)

BLUE = (39, 101, 168)
BLUE_F = (241, 247, 253)
AMBER = (168, 100, 26)
AMBER_F = (255, 248, 236)
GREEN = (39, 116, 84)
GREEN_F = (239, 249, 244)
INDIGO = (83, 68, 148)
INDIGO_F = (245, 243, 252)
ROSE = (150, 54, 82)
ROSE_F = (253, 241, 245)

_font_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    key = (path, size)
    if key not in _font_cache:
        _font_cache[key] = ImageFont.truetype(path, size * S, index=0)
    return _font_cache[key]


def text_w(draw: ImageDraw.ImageDraw, txt: str, f: ImageFont.FreeTypeFont) -> float:
    if not txt:
        return 0.0
    box = draw.textbbox((0, 0), txt, font=f)
    return box[2] - box[0]


def fit(draw, txt, path, size, max_w, min_size=16):
    """Return a font whose rendered width <= max_w (best effort)."""
    s = size
    while s > min_size:
        f = font(path, s)
        if text_w(draw, txt, f) <= max_w:
            return f
        s -= 1
    return font(path, min_size)


def dashed_line(draw, p0, p1, color, width=1, dash=9, gap=6):
    x0, y0 = p0
    x1, y1 = p1
    dist = math.hypot(x1 - x0, y1 - y0)
    if dist == 0:
        return
    ux, uy = (x1 - x0) / dist, (y1 - y0) / dist
    pos = 0.0
    while pos < dist:
        end = min(pos + dash, dist)
        draw.line(
            [(x0 + ux * pos) * S, (y0 + uy * pos) * S,
             (x0 + ux * end) * S, (y0 + uy * end) * S],
            fill=color, width=max(1, int(round(width * S))),
        )
        pos = end + gap


def dashed_round_rect(draw, x0, y0, x1, y1, r, color, width=1.5, dash=9, gap=6):
    w = max(1, int(round(width * S)))
    dashed_line(draw, (x0 + r, y0), (x1 - r, y0), color, width, dash, gap)
    dashed_line(draw, (x0 + r, y1), (x1 - r, y1), color, width, dash, gap)
    dashed_line(draw, (x0, y0 + r), (x0, y1 - r), color, width, dash, gap)
    dashed_line(draw, (x1, y0 + r), (x1, y1 - r), color, width, dash, gap)
    draw.arc([x0 * S, y0 * S, (x0 + 2 * r) * S, (y0 + 2 * r) * S], 180, 270, fill=color, width=w)
    draw.arc([(x1 - 2 * r) * S, y0 * S, x1 * S, (y0 + 2 * r) * S], 270, 360, fill=color, width=w)
    draw.arc([x0 * S, (y1 - 2 * r) * S, (x0 + 2 * r) * S, y1 * S], 90, 180, fill=color, width=w)
    draw.arc([(x1 - 2 * r) * S, (y1 - 2 * r) * S, x1 * S, y1 * S], 0, 90, fill=color, width=w)


def arrow(draw, pts, color, width=2, head=10, halo=False):
    """Polyline with a filled arrow head at the last point."""
    scaled = [(x * S, y * S) for x, y in pts]
    if halo:
        for a, b in zip(scaled, scaled[1:]):
            draw.line([a, b], fill=WHITE, width=max(1, int((width + 5) * S)), joint="curve")
    for a, b in zip(scaled, scaled[1:]):
        draw.line([a, b], fill=color, width=max(1, int(round(width * S))), joint="curve")
    (x0, y0), (x1, y1) = scaled[-2], scaled[-1]
    ang = math.atan2(y1 - y0, x1 - x0)
    hl = head * S
    hw = head * 0.62 * S
    tip = (x1, y1)
    left = (x1 - hl * math.cos(ang) + hw * math.sin(ang),
            y1 - hl * math.sin(ang) - hw * math.cos(ang))
    right = (x1 - hl * math.cos(ang) - hw * math.sin(ang),
             y1 - hl * math.sin(ang) + hw * math.cos(ang))
    if halo:
        draw.polygon([tip, left, right], fill=WHITE)
        # slightly smaller head on top
        cl = (hl - 5 * S)
        cw = (hw - 3 * S)
        left = (x1 - cl * math.cos(ang) + cw * math.sin(ang),
                y1 - cl * math.sin(ang) - cw * math.cos(ang))
        right = (x1 - cl * math.cos(ang) - cw * math.sin(ang),
                 y1 - cl * math.sin(ang) + cw * math.cos(ang))
    draw.polygon([tip, left, right], fill=color)


def label(draw, x, y, txt, color=LABEL, size=18, anchor="mm", bold=False):
    f = font(F_BOLD if bold else F_REG, size)
    draw.text((x * S, y * S), txt, font=f, fill=color, anchor=anchor,
              stroke_width=5, stroke_fill=WHITE)


def dot(draw, x, y, color, r=4):
    draw.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=color)


def group_frame(draw, x0, y0, x1, y1, num, title, color, fill=None):
    if fill:
        draw.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=14 * S, fill=fill)
    dashed_round_rect(draw, x0, y0, x1, y1, 14, FRAME, width=1.4)
    cx, cy, r = x0 + 20, y0 + 21, 13
    draw.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=color)
    draw.text((cx * S, (cy + 0.5) * S), str(num), font=font(F_BOLD, 17),
              fill=WHITE, anchor="mm")
    draw.text(((x0 + 42) * S, (y0 + 10) * S), title,
              font=font(F_BOLD, 30), fill=color, anchor="la")


def box(draw, x0, y0, x1, y1, accent, fill, lines, title_size=32, body_size=26, tag=""):
    draw.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=10 * S,
                           fill=fill, outline=accent, width=2 * S)
    inner_w = (x1 - x0 - 22)
    rendered = []
    for txt, kind in lines:
        if kind == "title":
            path, size = F_BOLD, title_size
        elif kind == "small":
            path, size = F_REG, body_size - 2
        else:
            path, size = F_REG, body_size
        f = fit(draw, txt, path, size, inner_w)
        rendered.append((txt, kind, f, size))

    heights = []
    for txt, kind, f, size in rendered:
        if kind == "title":
            heights.append(size * 1.15)
        elif kind == "small":
            heights.append(size * 1.12)
        else:
            heights.append(size * 1.22)
    gap_after_title = 5
    total = sum(heights) + gap_after_title
    if total > (y1 - y0) - 6:
        print(f"  !! overflow {tag}: {total:.0f} > {y1 - y0}  {lines[0][0]}")
    y = y0 + max(4, (y1 - y0 - total) / 2)

    for i, (txt, kind, f, size) in enumerate(rendered):
        color = accent if kind in ("title", "port") else (INK if kind == "detail" else MUTED)
        draw.text(((x0 + x1) / 2 * S, (y + heights[i] / 2) * S),
                  txt, font=f, fill=color, anchor="mm")
        y += heights[i] + (gap_after_title if kind == "title" else 0)


def output_box(draw, x0, y0, x1, y1, accent, fill, title, details):
    draw.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=10 * S,
                           fill=fill, outline=accent, width=2 * S)
    cx = (x0 + x1) / 2
    draw.text((cx * S, (y0 + 24) * S), title, font=font(F_BOLD, 27), fill=accent, anchor="mm")
    yy = y0 + 52
    for d in details:
        f = fit(draw, d, F_REG, 22, x1 - x0 - 20)
        draw.text((cx * S, yy * S), d, font=f, fill=INK, anchor="mm")
        yy += 26


def main():
    img = Image.new("RGB", (W * S, H * S), WHITE)
    draw = ImageDraw.Draw(img)

    # ---------------- header ----------------
    draw.text((40 * S, 22 * S), "8 通道数字时序分析装置 · 系统总体框图",
              font=font(F_BOLD, 34), fill=INK, anchor="la")
    meta = "顶层 top_ext_core｜EGO1 XC7A35T-1CSG324C｜单 100 MHz 时钟域｜VGA 640×480@60"
    draw.text((1860 * S, 38 * S), meta, font=font(F_REG, 21), fill=MUTED, anchor="ra")

    # ---------------- global clock / reset strip ----------------
    draw.rounded_rectangle([40 * S, 70 * S, 1860 * S, 115 * S], radius=8 * S,
                           fill=(244, 246, 248), outline=(200, 205, 211), width=1 * S)
    gtxt = ("全局：clk_100m = P17（100 MHz，唯一时钟）｜ rst_n = S6（低有效）｜ "
            "pix_en（25 MHz）与 shift_en（采样节拍）只作使能，不产生派生时钟")
    draw.text((950 * S, 92 * S), gtxt, font=font(F_REG, 22), fill=MUTED, anchor="mm")

    # =========================================================
    # ① 8-channel sampling
    # =========================================================
    group_frame(draw, 25, 145, 600, 800, 1, "8 路采样", BLUE, (250, 252, 255))
    box(draw, 40, 190, 315, 640, BLUE, BLUE_F, [
        ("shift_gen_sel", "title"),
        ("内置自测源", "detail"),
        ("3 个 shift_gen 实例", "detail"),
        ("100 / 50 / 20 kHz", "detail"),
        ("S4 切换采样档位", "detail"),
        ("8 位 walking-1 循环移位", "detail"),
        ("S6 复位初值 0x80", "detail"),
        ("切换档位自动重采", "detail"),
        ("→ sig_out[7:0]", "port"),
        ("→ shift_en", "port"),
    ], title_size=36, body_size=29, tag="shift")
    box(draw, 335, 190, 585, 380, BLUE, BLUE_F, [
        ("input_sync", "title"),
        ("外部 8 路输入（J5）", "detail"),
        ("ext_in[7:0] 两级同步", "detail"),
        ("→ ext_sync[7:0]", "port"),
    ], tag="input")
    box(draw, 335, 410, 585, 640, BLUE, BLUE_F, [
        ("src_select", "title"),
        ("S1 源选择", "detail"),
        ("内置 / 外部二选一", "detail"),
        ("S6 复位不改变源选择", "detail"),
        ("S1 切换自动重采", "detail"),
        ("→ din[7:0]", "port"),
    ], tag="src")

    # =========================================================
    # ② trigger compare + capture
    # =========================================================
    group_frame(draw, 640, 145, 1215, 800, 2, "触发比较与捕获控制", AMBER, (255, 252, 247))
    box(draw, 660, 190, 1195, 335, AMBER, AMBER_F, [
        ("trigger_word", "title"),
        ("SW[7:0] 拨码两级同步", "detail"),
        ("one-hot 判定 + STRICT 口径", "detail"),
        ("→ TW[7:0]", "port"),
    ], tag="tw")
    box(draw, 660, 360, 1195, 505, AMBER, AMBER_F, [
        ("trigger_compare", "title"),
        ("8 位全等比较（XNOR + 与树）", "detail"),
        ("匹配上升沿检测", "detail"),
        ("→ trig_pulse（1 拍）", "port"),
    ], tag="cmp")
    box(draw, 660, 530, 1195, 680, AMBER, AMBER_F, [
        ("capture_ctrl", "title"),
        ("IDLE 自由滚写 → CAPTURE 采 640 点", "detail"),
        ("DONE 冻结：captured = 1", "detail"),
        ("→ wr_en、capturing、captured", "port"),
    ], tag="cap")
    box(draw, 660, 705, 1195, 790, AMBER, AMBER_F, [
        ("auto_rearm（DIP0）", "title"),
        ("连续采集：保持 100 ms，帧首自动重启  → restart", "small"),
    ], title_size=25, body_size=22, tag="auto")

    # =========================================================
    # ③ BRAM cache + display window
    # =========================================================
    group_frame(draw, 1255, 145, 1830, 800, 3, "BRAM 波形缓存与显示窗口", GREEN, (249, 253, 251))
    box(draw, 1275, 190, 1810, 370, GREEN, GREEN_F, [
        ("触发位置 + 窗口偏移", "title"),
        ("S2：trig_mode 0/1/2 → trig_px 0/320/639", "detail"),
        ("offset = 0/8/15（内置）", "detail"),
        ("offset = 0/320/639（外部）", "detail"),
        ("→ start_addr = wr_addr − offset (mod 640)", "port"),
    ], tag="offset")
    box(draw, 1275, 400, 1810, 590, GREEN, GREEN_F, [
        ("wave_ram｜波形缓存 640×8", "title"),
        ("简单双口 BRAM：1 写 2 读", "detail"),
        ("环形写地址；同步读（晚 2 拍）", "detail"),
        ("读口 1 → 渲染；读口 2 → 游标 / LED", "detail"),
        ("→ rd_data[7:0]、cur_data[7:0]", "port"),
    ], tag="ram")
    box(draw, 1275, 620, 1670, 795, GREEN, GREEN_F, [
        ("disp_window", "title"),
        ("帧首锁存，一帧内不变", "detail"),
        ("未冻结每 4 帧滚 1 点；hold 时锁定", "detail"),
        ("← start_addr / frame_start", "port"),
        ("→ disp_base[9:0]", "port"),
    ], tag="disp")

    # =========================================================
    # ④ VGA timing + render
    # =========================================================
    group_frame(draw, 25, 830, 1215, 1150, 4, "VGA 时序控制与渲染", INDIGO, (251, 250, 254))
    box(draw, 45, 875, 400, 1055, INDIGO, INDIGO_F, [
        ("vga_timing", "title"),
        ("800 × 525 计数", "detail"),
        ("25 MHz 像素使能 pix_en", "detail"),
        ("HS / VS、pix_x/y、disp_en", "detail"),
        ("→ frame_start（帧首）", "port"),
    ], tag="vga")
    box(draw, 440, 875, 840, 1055, INDIGO, INDIGO_F, [
        ("wave_render / _x", "title"),
        ("内置 STEP=40：16 点/屏", "detail"),
        ("外部 STEP=1：640 点/屏", "detail"),
        ("8 行波形 + 触发橙线 + 游标白线", "detail"),
        ("→ rd_addr、rgb[11:0]", "port"),
    ], tag="render")
    box(draw, 880, 875, 1195, 1055, INDIGO, INDIGO_F, [
        ("text_overlay", "title"),
        ("font_rom 16×16 点阵", "detail"),
        ("底部 TW=xx Fs=xxx kHz", "detail"),
        ("→ text_color 叠加到 rgb", "port"),
    ], tag="text")

    # =========================================================
    # ⑤ cursor control
    # =========================================================
    group_frame(draw, 1255, 830, 1830, 1150, 5, "游标控制", ROSE, (254, 249, 251))
    box(draw, 1275, 878, 1810, 978, ROSE, ROSE_F, [
        ("游标取样", "title"),
        ("内置 cursor_x/40；外部 cursor_x", "detail"),
        ("→ cursor_rd_addr（读口 2）", "port"),
    ], title_size=27, body_size=23, tag="samp")
    box(draw, 1275, 1010, 1810, 1148, ROSE, ROSE_F, [
        ("按键消抖 + 游标控制", "title"),
        ("S3 / S0 消抖 10 ms；长按 400 ms 后连发", "detail"),
        ("cursor_ctrl：0～639，到头停、不回绕", "detail"),
        ("→ cursor_x[9:0]", "port"),
    ], title_size=27, body_size=21, tag="keys")

    # =========================================================
    # outputs
    # =========================================================
    output_box(draw, 760, 1180, 1160, 1300, INDIGO, INDIGO_F,
               "VGA 接口", ["R/G/B 各 4 位 + HS/VS", "640×480 @ 60 Hz"])
    output_box(draw, 1450, 1180, 1830, 1300, ROSE, ROSE_F,
               "LED 输出", ["LD0～LD7：游标处 8 路电平", "状态灯：capturing /", "captured / hold"])

    # ---------------- notes / legend ----------------
    draw.rounded_rectangle([25 * S, 1180 * S, 720 * S, 1300 * S], radius=10 * S,
                           fill=(248, 249, 250), outline=(206, 210, 216), width=1 * S)
    draw.text((43 * S, 1194 * S), "读图说明", font=font(F_BOLD, 22), fill=INK, anchor="la")
    notes = [
        "粗线：8 位采样 / 显示数据；细线：控制与地址；虚线框：五个功能域边界。",
        "全部逻辑同步于 100 MHz；pix_en、shift_en 只作使能，无派生时钟与 CDC。",
        "采样数据 din 同时进入触发比较与 wave_ram；显示窗口只在帧首更新。",
    ]
    yy = 1224
    for n in notes:
        f = fit(draw, n, F_REG, 20, 655)
        draw.text((43 * S, yy * S), n, font=f, fill=MUTED, anchor="la")
        yy += 24

    # =========================================================
    # connections
    # =========================================================
    # A -> C, B -> C
    arrow(draw, [(315, 520), (335, 520)], BLUE, 2.4, 9)
    arrow(draw, [(460, 380), (460, 410)], BLUE, 2.4, 9)
    label(draw, 472, 395, "ext_sync[7:0]", BLUE, 15, anchor="lm")

    # din: src_select -> trigger_compare and -> wave_ram
    arrow(draw, [(585, 520), (620, 520), (620, 475), (660, 475)], BLUE, 3.0, 10)
    label(draw, 630, 500, "din[7:0]", BLUE, 14)
    arrow(draw, [(620, 475), (620, 132), (1230, 132), (1230, 450), (1275, 450)],
          BLUE, 3.0, 10)
    label(draw, 930, 132, "din[7:0] → wave_ram 写数据", BLUE, 17, bold=True)
    dot(draw, 620, 475, BLUE)

    # shift_en -> capture_ctrl.sample_en
    arrow(draw, [(40, 565), (32, 565), (32, 770), (620, 770), (620, 585), (660, 585)],
          (78, 118, 148), 1.8, 8)
    label(draw, 330, 770, "shift_en（采样节拍）→ sample_en", (62, 100, 128), 16)

    # trigger_word -> compare -> capture
    arrow(draw, [(930, 335), (930, 360)], AMBER, 2.0, 8)
    label(draw, 946, 347, "TW[7:0]", AMBER, 15, anchor="lm")
    arrow(draw, [(930, 505), (930, 530)], AMBER, 2.0, 8)
    label(draw, 946, 517, "trig_pulse", AMBER, 15, anchor="lm")

    # capture -> wave_ram write enable
    arrow(draw, [(1195, 560), (1220, 560), (1220, 500), (1275, 500)], AMBER, 2.2, 9)

    # auto_rearm handshake
    arrow(draw, [(900, 705), (900, 680)], AMBER, 1.6, 7)
    label(draw, 914, 692, "restart", AMBER, 14, anchor="lm")
    arrow(draw, [(1000, 680), (1000, 705)], AMBER, 1.6, 7)
    label(draw, 1014, 692, "captured", AMBER, 14, anchor="lm")

    # window calc <-> wave_ram
    arrow(draw, [(1350, 370), (1350, 400)], GREEN, 2.0, 8)
    arrow(draw, [(1450, 400), (1450, 370)], GREEN, 2.0, 8)

    # display bus: trig_px + rd_data + disp_base -> renderer
    arrow(draw, [(1275, 280), (1240, 280), (1240, 812), (650, 812), (650, 875)],
          GREEN, 3.0, 10)
    arrow(draw, [(1275, 550), (1240, 550)], GREEN, 2.4, 8)
    arrow(draw, [(1450, 790), (1450, 812)], GREEN, 2.4, 8)
    dot(draw, 1240, 550, GREEN)
    dot(draw, 1240, 812, GREEN)
    dot(draw, 1450, 812, GREEN)
    label(draw, 950, 812, "disp_base / trig_px / rd_data[7:0]", GREEN, 17, bold=True)

    # VGA pipeline
    arrow(draw, [(400, 965), (440, 965)], INDIGO, 2.2, 9)
    arrow(draw, [(840, 965), (880, 965)], INDIGO, 2.2, 9)
    arrow(draw, [(1040, 1055), (1040, 1180)], INDIGO, 2.2, 9, halo=True)
    label(draw, 1052, 1115, "R/G/B + HS/VS", INDIGO, 16, anchor="lm")

    # cursor_x -> renderer (bottom route)
    arrow(draw, [(1400, 1148), (1400, 1165), (760, 1165), (760, 1055)], ROSE, 2.2, 9)
    label(draw, 1000, 1155, "cursor_x[9:0]", ROSE, 16, bold=True)
    # cursor sample address -> wave_ram read port 2
    arrow(draw, [(1700, 878), (1700, 590)], ROSE, 2.2, 9)
    label(draw, 1712, 740, "cursor_rd_addr", ROSE, 15, anchor="lm")
    # cursor_x -> sampling box
    arrow(draw, [(1540, 1010), (1540, 978)], ROSE, 1.8, 7)
    label(draw, 1554, 994, "cursor_x", ROSE, 13, anchor="lm")

    # cur_data -> LED (right edge)
    arrow(draw, [(1810, 500), (1860, 500), (1860, 1240), (1830, 1240)], ROSE, 2.2, 9)

    # ---------------- save ----------------
    out = img.resize((W, H), Image.LANCZOS)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_system_block_top_ext.png")
    out.save(path, dpi=(300, 300))
    print("saved", path, out.size)


if __name__ == "__main__":
    main()
