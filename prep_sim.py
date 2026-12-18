# -*- coding: utf-8 -*-
import shutil, os

BASE = os.path.dirname(os.path.abspath(__file__))
sim_dir = os.path.join(BASE, "sim")
src_dir = os.path.join(BASE, "src")
os.makedirs(sim_dir, exist_ok=True)

# 1) 拷贝我自己写的 3 个模块（已是 UTF-8）
for f in ["shift_gen.v", "trigger_compare.v", "capture_ctrl.v"]:
    shutil.copy(os.path.join(src_dir, f), os.path.join(sim_dir, f))

# 2) 队友的 GBK 文件转成 UTF-8（无 BOM）
gbk_files = [
    ("<外部输入>/top_shift_ram.v", "top_shift_ram.v"),
    ("<外部输入>/wave_ram.v",      "wave_ram.v"),
]
for src, dst in gbk_files:
    raw = open(src, "rb").read()
    text = None
    for enc in ("gbk", "gb18030"):
        try:
            text = raw.decode(enc)
            break
        except Exception:
            continue
    if text is None:
        raise SystemExit("decode failed: " + src)
    if not text.lstrip().startswith("`timescale"):
        text = "`timescale 1ns / 1ps\n" + text
    with open(os.path.join(sim_dir, dst), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)

print("prepared:")
for f in sorted(os.listdir(sim_dir)):
    print(" ", f, os.path.getsize(os.path.join(sim_dir, f)), "bytes")
