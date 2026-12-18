# 8 通道数字时序分析装置 · 提交材料（final）

打包时间：2026-11-22　目标器件：Xilinx Artix-7 XC7A35T-1CSG324C（EGO1）

## 目录

```
final/
├─ 01_报告/
│  ├─ FPGA 8 通道数字时序分析报告-定稿.docx   ← 已插入图 2-1 系统总体框图
│  ├─ 图2-1_系统总体框图.png                   ← 可单独插入/放大查看
│  └─ fig/                                     ← 报告用全部插图（框图、捕获时序、触发模式、VGA 映射、时钟域）
├─ 02_RTL/                                     ← 可综合源码（top_ext_core / top_unstrict / top_strict 及全部子模块、XDC）
├─ 03_仿真/                                    ← 7 个自检 testbench + smoke 整机 testbench + 一键脚本（run_sim.bat 等）
├─ 04_资源与时序/                               ← Vivado 2020.2 实现后 util / util_hier / timing / DRC / methodology
├─ 05_实测截图/                                 ← 板级 VGA 波形、触发橙线、游标与 LED 特写
└─ README.md
```

## 报告重点与材料对应

| 报告要求 | 报告位置 | 支撑材料 |
|---|---|---|
| a) 系统架构：五功能域模块划分与系统框图 | 2.2 系统框图（图 2-1） | `01_报告/图2-1_系统总体框图.png`、`02_RTL/` |
| b) 触发逻辑：拨码触发字、8 位逐位比较、捕获一周期 | 3.1 数据采集与触发系统、3.2 触发位置 | `trigger_word.v`、`trigger_compare.v`、`capture_ctrl.v`、`tb_top_shift_ram.v` |
| c) VGA 显示：8 路坐标映射、三种触发位置切换 | 3.2、3.4 VGA 时序控制 | `vga_timing.v`、`wave_render.v`、`wave_render_x.v`、`tb_wave_render.v` |
| d) 游标与状态：竖线游标、8 LED 同步 | 3.5 光标控制与按键消抖 | `cursor_ctrl.v`、`key_debounce.v`、`key_repeat.v`、`tb_cursor.v` |
| e) 发挥项：2 周期回放、20/50/100 kHz、VGA 文字、单次/连续 | 3.1～3.5、5.3 | `shift_gen_sel.v`、`clk_gear.v`、`text_overlay.v`、`auto_rearm.v`、`tb_top_ext.v` |
| 仿真：触发比较 / BRAM / VGA / 游标 | 5.1 仿真测试 | `03_仿真/`（tb_top_shift_ram、tb_wave_render、tb_cursor、tb_top_ext 等） |
| 实测：8 路波形、触发切换、游标、LED | 5.2 板级测试 | `05_实测截图/`、报告图 5-1～5-4 |
| 自测源与外部源测试 | 5.3 | `shift_gen.v`、`src_select.v`、`input_sync.v`、报告 5.3 节 |
| 资源利用率与 WNS | 4.2、4.3 | `04_资源与时序/top_unstrict_util.rpt`、`top_unstrict_timing.rpt` |

## 关键数据（top_unstrict，2026-11-22 构建）

- LUT 742 / FF 536 / BRAM 2（RAMB18）/ IOB 49
- WNS +0.748 ns，WHS +0.122 ns，100 MHz 约束收敛，DRC 0、Methodology 0
- 采样 20/50/100 kHz（DIV=5000/2000/1000），缓存 640×8，VGA 640×480@60

## 复现

- 仿真：进入 `03_仿真/`，运行 `run_sim.bat`（Vivado 2020.2 xsim，需已配置 xvlog/xelab/xsim）。
- 综合/实现：`02_RTL/` 中 `top_unstrict.v` 为主位流顶层，`top_strict.v` 为严格触发字版本；约束 `EGO1.xdc` + `top_ext_extra.xdc`。
