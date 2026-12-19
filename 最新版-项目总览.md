# 8 通道数字时序分析装置 · 项目总览（最新版）

> 最后更新：2026-12-19
> 作用：把工作区 `docs\` 里散落的一堆 md（00~13、设计亮点、README、项目交接、排障日志等）合并成一份最新总览。
> 平台：EGO1（XC7A35T-1CSG324C，100 MHz 单时钟），Vivado 2020.2。
> 最终交付顶层：`top_strict` / `top_unstrict` → `top_ext_core`；本分支另有
> `top_merged`（T5 运行时选 strict/unstrict，见下方分支说明）。`src\top.v` 是旧基础版，不进最终 bit。

---

## 分支说明：`feat/merged-strict-select`（T5 运行时切换 strict / unstrict）

> 本分支基于 `feat/pretrigger-capture`（保留 1280 真预触发），把原来两个只差
> `TRIG_STRICT` 参数的 `top_strict` / `top_unstrict` 合成一个 **`top_merged`**。
> 仍保留原来的两个顶层作为对照，旧位流行为不受影响。

- **T5 拨码**（小 DIP 最右第 8 位，官方 SW_DIP0，空闲位）：
  - `strict_dip = 0`：宽松（内置源非独热回落 `0x80`）
  - `strict_dip = 1`：严格（内置源非独热原样比较，永不触发）
- **一个核心，不复制 BRAM**：`top_merged` 只例化一个 `top_ext_core`；运行时模式
  由 `trigger_word` 的 `strict_dip` 决定。`top_strict` / `top_unstrict` 把
  `strict_dip` 固定接 0（前者仍由 `TRIG_STRICT=1` 强制严格）。
- **稳定切换**：`strict_dip` 与 8 位触发字一起做两级同步 + 10 ms 稳定确认；
  换模式会写入同一套 `restart`，当前捕获会清掉并按新模式重新武装。
- **原有功能保留**：U3 仍是单次/连续（`dip_cont`），8 个大拨码仍是触发字，
  S1/S2/S3/S0/S4/S6、外部 8 路、VGA 和游标均不变。
- **使用**：
  ```cmd
  scripts\build_ext.bat top_merged
  scripts\program_ext.bat top_merged
  ```
- **验证**：`scripts\run_tb_ext.bat` 增加 `tb_top_merged`，覆盖上电严格、
  T5=0 捕获、T5=1 清除旧捕获并保持滚动、再切回 T5=0 重捕。
- **综合结果（2026-12-19）**：top_merged = LUT 901 / FF 609 / BRAM 2×RAMB18，
  WNS +0.542 ns，WHS +0.038 ns，DRC/Methodology 均 0；
  位流在 `build\top_merged.bit`（未烧板）。同时重新构建的 top_unstrict / top_strict：
  LUT 883 / 880，FF 605 / 605，WNS +0.546 / +0.553 ns，DRC/Methodology 均 0。

---

## 分支说明：`feat/pretrigger-capture`（真预触发 1280 缓存版）

> 本分支从 `main` 切出，只验证“触发前样本必须真的在触发前采”的版本。
> `top_strict` / `top_unstrict` 顶层与管脚不变；下面第 0~13 节描述主线，分支差异以本节和
> [`docs/15-预触发捕获-1280缓存.md`](<docs/15-预触发捕获-1280缓存.md>) 为准。

- **问题**：旧版 `top_ext_core` 的 IDLE 虽然一直自由写，但触发后 CAPTURE 仍写满 640 点，
  640 深环形缓存的“触发前历史”会被新数据整圈覆盖；右/中触发窗口里的预触发段其实是
  触发后数据的尾巴（walking-1 因为 640 是 8 的整数倍，看不出来）。
- **改法（方案 B）**：ext 版环形缓存改为 **1280×8 = 640 点触发前历史 + 640 点触发后**。
  触发后 `capture_ctrl` 仍只再写 640 点就冻结；显示窗口仍是 640 点。
  冻结后按 S2 切左/中/右，三种位置都能取到真正的触发前/后样本。
- **历史有效门控**：复位、换触发字、换源/换档后，先采满 640 个有效历史点（`HIST_MIN=640`）
  才允许触发，避免右触发刚上电时窗口里出现复位值或旧数据。
- **稳定字修复**：`trigger_word` 的 `tw`/`sw_sync` 使用稳定 10 ms 的 `sw_stable`；
  复位后首轮确认前、换字过渡期间 `restart` 保持有效，压住 `capture_ctrl`，
  非独热字上电/拨码中途不会再出现短暂误捕获。
- **兼容性**：基础 `src/top.v` 和 `sim/top_shift_ram.v` 仍走默认 640 深度/10 位地址；
  只有 `top_ext_core` 例化 1280 深度 / 11 位地址。
- **验证**：`scripts\run_tb_ext.bat` 现在额外跑 `tb_pretrigger`（真预触发窗口逐点比对）
  和 `tb_trigger_word`（稳定字/过渡门控）；`scripts\run_sim.bat` 基础回归同样通过。
- **综合结果（2026-12-19，合并版分支代码重新构建）**：top_unstrict / top_strict =
  LUT 883 / 880，FF 605 / 605，BRAM 均 2×RAMB18，WNS +0.546 / +0.553 ns，
  DRC/Methodology 均 0；位流在 `build\top_unstrict.bit` / `build\top_strict.bit`（未烧板）。

---

## 0. 30 秒速览

**一句话**：用 20/50/100 kHz 三档采样 8 路数字信号（内置 walking-1 或 J5 外部 8 路），存进 1280×8 环形 BRAM（本分支 ext 版；旧基础版仍 640×8）；拨码设 8 位触发字，8 路完全匹配时触发、再采满 640 点冻结；VGA 以 8 行不重叠方式显示波形，支持左/中/右三种触发位置、可左右移动的竖线游标、8 个 LED 实时显示游标处电平，并在屏幕底部叠加 `TW=xx Fs=xxxkHz T=±NNNNNus` 文字；DIP 切换单次/连续采集。全部逻辑运行在单一 100 MHz 时钟域，无 MMCM/PLL、无跨时钟域。

### 最终指标（2026-12-17 构建，含游标时间文字）

| 项 | top_unstrict | top_strict |
|---|---|---|
| WNS / WHS | **+0.294 / +0.119 ns** | **+0.413 / +0.119 ns** |
| Slice LUT | 860（4.13%） | 855（4.11%） |
| Slice FF | 581（1.40%） | 581（1.40%） |
| Block RAM | 1 Tile = 2×RAMB18（2%） | 2×RAMB18（2%） |
| DSP | 0 | 0 |
| Bonded IOB | 49 | 49 |
| DRC / Methodology | 0 / 0 | 0 / 0 |

> 历史对照：基础版 `top.v` 是 LUT 313 / FF 264 / WNS +1.831；外部完整版初版（11-22）是 742/536（unstrict）、764/536（strict）、WNS +0.748/+0.810；12-17 加游标时间读数后 LUT 升到 860/855、WNS 降到 +0.294/+0.413，仍收敛。

---

## 1. 功能清单（基本 + 发挥，全部已实现）

### 1.1 基本功能

| # | 功能 | 实现 |
|---|---|---|
| 1 | 8 路采样 | 内置 walking-1 自测源（`shift_gen`）；外部 J5 8 路（`input_sync` 两级同步） |
| 2 | 拨码预置 8 位触发字 | `sw[7:0]` → `trigger_word`（两级同步 + 稳定 10ms 的 `sw_stable` 作触发字 + one-hot/回落 + 同拍 restart；`tw_valid=0` 时 restart 持续有效压住 capture_ctrl） |
| 3 | 8 路逐位比较触发 | `trigger_compare`：8 个 XNOR + 与树，匹配上升沿出 1 拍 `trig_pulse` |
| 4 | 触发捕获 + 缓存一周期 | `capture_ctrl` IDLE/CAPTURE/DONE，采 640 点冻结；`wave_ram` 640×8 环形 |
| 5 | VGA 8 行不重叠波形 | `vga_timing` + `wave_render`（内置 STEP=40）/ `wave_render_x`（外部 STEP=1） |
| 6 | 三种触发位置 | S2 循环：左/中/右 = 触发开始跟踪 / 中心触发 / 触发终止跟踪，trig_px 0/320/639 |
| 7 | 竖线游标左右移动 | `cursor_ctrl` 0~639，短按 1px、长按连发，边界停 |
| 8 | 8 个 LED 同步游标电平 | `cursor_samp = cursor_x/STEP` → `cursor_rd_addr` → `cur_data` → LD0~LD7 |
| 9 | 按键消抖/复位 | `key_debounce` ×4 + `key_repeat`；S6 低有效复位 |

### 1.2 发挥功能（四项 + 一项追加）

| # | 发挥项 | 实现 | 状态 |
|---|---|---|---|
| A | 2 个移位循环周期回放 | 内置 `STEP_INT=40`，一屏 16 点 = 2×8 步周期 | ✅ |
| B | 20/50/100 kHz 档位切换 | `clk_gear`（S4）+ `shift_gen_sel` 三实例 | ✅ |
| C | VGA 文字（触发字、采样频率） | `text_overlay` + `font_rom`，y=464 | ✅ |
| C+ | VGA 追加游标时间读数 | `T=±NNNNNus`（26 字符），**12-17 工作区新增** | ✅（**终稿目录未同步**） |
| D | 单次/连续采集 | `auto_rearm`，DIP U3 切换 | ✅（仿真 + 上板 20kHz 验证） |

---

## 2. 系统架构

### 2.1 模块划分（最终 ext 版，23 个 RTL + 3 个 xdc；`top_merged` 用 T5）

| 模块 | 一句话职责 | 关键输入 → 输出 |
|---|---|---|
| `shift_gen` | 100 MHz 分频出 shift_en，8 位 walking-1 | clk → shift_en, sig_out |
| `shift_gen_sel` | 3×shift_gen（100/50/20k）+ 档位 mux | sel → shift_en, sig_out |
| `clk_gear` | S4 循环 sel[1:0] + fs_khz | pulse → sel, fs_khz |
| `input_sync` | 外部 8 路两级同步 | ext_in → ext_sync |
| `trigger_word` | 拨码 + `strict_dip` 稳定确认 → 触发字（one-hot/回落/restart） | sw, strict_dip → tw_internal, tw_restart |
| `src_select` | S1 内置/外部二选一 + 触发字；透传 `strict_dip` | … → din, trigger_word, src_pulse |
| `trigger_compare` | 8 位全等 + 上升沿单拍 | din, trigger_word → trig_pulse |
| `capture_ctrl` | IDLE 自由滚写 / CAPTURE 640 / DONE 冻结 | sample_en, trig_pulse, restart → wr_en, capturing, captured |
| `auto_rearm` | DIP 连续模式：保持 100ms 帧首 restart | dip_cont, captured, frame_start → restart |
| `wave_ram` | 环形 BRAM，1 写 2 读；默认 640×8，ext 预触发版 1280×8/11 位 | wr_* → rd_data, rd_data2, wr_addr |
| `disp_window` | 帧首锁窗口起点，防撕裂/慢滚 | frame_start, hold, start_addr → disp_base |
| `vga_timing` | 800×525，640×480@60 | clk → hsync, vsync, pix_x/y, pix_en, disp_en |
| `wave_render` | 内置渲染 STEP=40/NSAMP=16 | pix_*, disp_base, rd_data → rd_addr, rgb_int |
| `wave_render_x` | 外部渲染 STEP=1/NSAMP=640 | 同上 → rd_addr, rgb_ext |
| `text_overlay` | 底部 26 字符文字（TW/Fs/T） | pixel, trigger_word, fs_khz, neg, t4..0 → text_on, text_color |
| `font_rom` | 16×16 点阵字库（含 '-'、'u'） | code, row → bits |
| `cursor_ctrl` | 游标列 0~639，复位 100，边界停 | left/right 脉冲 → cursor_x |
| `key_debounce` | 两级同步 + 消抖（pulse+level） | key → key_out, key_level |
| `key_repeat` | 长按连发（400ms 后每 4ms） | level → pulse |
| `top_ext_core` | 完整功能核心，只例化连线 | 板级端口 → 各模块 |
| `top_strict` / `top_unstrict` | 参数薄壳（TRIG_STRICT 1/0） | 板级端口 → top_ext_core |
| `EGO1.xdc` | 基础引脚 + 100MHz 约束 | — |
| `top_ext_extra.xdc` | ext_in / S1 / S4 / DIP 引脚 + false_path | — |

### 2.2 数据流（谁把什么带给谁）

```
S4 ─► clk_gear ──sel──► shift_gen_sel ──shift_en──► capture_ctrl.sample_en
        └──fs_khz──────────────────────┼──► text_overlay
                                       └──sig_out──► src_select
sw[7:0] ─► trigger_word ──tw_internal──► src_select ──trigger_word──► trigger_compare
                     └──tw_restart──► capture_ctrl.restart
ext_in[7:0] ─► input_sync ─► src_select
S1 ─► src_select ──src_pulse──► capture_ctrl.restart；use_ext ──► mux/offset/text

src_select ──din──┬─► trigger_compare.signal_in
                  └─► wave_ram.wr_data
trigger_compare ──trig_pulse──► capture_ctrl
DIP0(U3) ─► auto_rearm ──auto_restart──► capture_ctrl.restart
restart_all = tw_restart | src_pulse | clk_pulse | auto_restart

capture_ctrl ──wr_en──► wave_ram
             ──captured──┬─► disp_window.hold / auto_rearm / 状态灯 / trig_px_show
wave_ram ──wr_addr──► start_addr = (wr_addr − offset) mod 640 ──► disp_window
         ──rd_data──► wave_render / wave_render_x
         ──rd_data2(cur_data)──► led[7:0]

disp_window ──disp_base──► 双渲染器 start_addr
vga_timing ──pix_x/pix_y/pix_en/disp_en/frame_start──► 渲染器/text/auto_rearm/disp_window
S2 ─► trig_mode ──trig_px──► offset(=use_ext?trig_px:trig_px/STEP_INT) + 渲染橙线
S3/S0 ─► key_debounce → key_repeat → cursor_ctrl ──cursor_x──► 渲染白线
        cursor_samp = use_ext ? cursor_x : cursor_x/STEP
        cursor_rd_addr = (disp_base + cursor_samp) mod 640 ──► wave_ram.rd_addr2 → cur_data

rgb = use_ext ? rgb_ext : rgb_int
rgb_final = text_on ? text_color : rgb ──► VGA R/G/B 12bit + HS/VS
```

### 2.3 关键参数（`top_ext_core`）

| 参数 | 值 | 含义 |
|---|---|---|
| TRIG_STRICT | 0(unstrict) / 1(strict) | 非 one-hot 触发字口径 |
| ZERO_TO_80 | 1 | strict 时全 0 回落 0x80 |
| USE_EXT_DEFAULT | 0 | 上电默认内置源 |
| STEP_INT | 40 | 内置 1 样点 40 列，一屏 16 点 |
| ROLL_FRAMES | 4 | 未冻结每 4 帧滚 1 点 |
| AUTO_HOLD_CNT | 10_000_000 | 连续模式保持 100ms |
| KEY_DEBOUNCE_CNT | 999_999 | 消抖 10ms |
| KEY_REPEAT_DELAY / INTERVAL | 40_000_000 / 400_000 | 长按 400ms 后每 4ms |
| TW_RESTART_CNT | 999_999 | 拨码稳定 10ms 算换字 |
| DIV_100K / 50K / 20K | 1000 / 2000 / 5000 | 采样分频 |

---

## 3. 关键实现与代码逻辑

### 3.1 触发捕获（无 ±1 偏差）

- `trigger_compare` 用 `trig_pulse = match && !match_d`（**上升沿**触发，不是电平）。
- `capture_ctrl` 加 `started` 门控：复位后 `sig_out=0x80` 是"没被采样节拍写进 RAM 的幽灵样点"，只有出现过至少一次 `sample_en` 才允许触发，保证 640 个地址全写、`window[0]` 就是触发字。
- 采满 640 点后 `wr_addr` 正好回到触发样点地址 A → `start_addr = (A − offset) mod 640`，触发点无 ±1 偏差。

### 3.2 触发位置（左/中/右）

`offset = use_ext ? trig_px : trig_px / STEP_INT`（trig_px 是像素 0/320/639）：

| 模式 | offset(内置/外部) | 现象 |
|---|---|---|
| 左（触发开始跟踪） | 0 / 0 | 触发点在第 0 列 |
| 中（中心触发） | 8 / 320 | 触发点居中，前后各一半 |
| 右（触发终止跟踪） | 15 / 639 | 触发点在最后一列 |

### 3.3 显示窗口（防撕裂）

`disp_window` 只在 `frame_start` 更新 `disp_base`：`hold(captured)=1` 锁 `start_addr`；`=0` 每 4 帧滚 1 点。`trig_px_show = captured ? trig_px : 999`（未冻结不画橙线）。

### 3.4 双渲染器

- 内置 `wave_render #(STEP=40, NSAMP=16)`：一屏 16 点 = 2 周期。
- 外部 `wave_render_x #(STEP=1, NSAMP=640)`：一屏 640 点全显示。
- 两者并联读同一 BRAM 口，只在 `rd_addr` 与 `rgb` 上 mux，互不干扰。
- 渲染两级流水线（坐标打两拍）对齐"地址寄存 1 拍 + BRAM 同步读 1 拍"，跳变竖线严格 1px。

### 3.5 VGA 时序

800×525，640×480@60；`pix_en` 每 4 拍 1 个（25MHz 等效），不产生新时钟。计数器 0 点在可视区左上角，hsync 首个低电平在 26.24µs、vsync 首个低电平在 15.68ms。

### 3.6 VGA 文字（最新：26 字符）

- 内容：`TW=xx Fs=xxxkHz T=±NNNNNus`（15→26 字符，12-17 新增 T）。
- `T` = 游标相对触发点的时间：`t_us = |cursor_samp − offset| × Ts`，Ts 随档位 = 10/20/50 µs。
- 乘法用**移位相加**实现（×10/20/50，绝不写 `*`），避免 DSP；幅值先寄存一拍再乘、BCD 再寄存一拍，整条链拆三段保时序。
- 前导零消隐、负数显示 `-`、正数显示空格；字库只补 `-`、`u` 两个字模。
- 纯组合覆盖：`rgb_final = text_on ? text_color : rgb`。

### 3.7 连续采集（auto_rearm）

`DIP U3=1` 连续、`=0` 单次。连续是"自动重触发"循环：

```
captured=1（冻结显示）
 ├─ 保持 100 ms（固定 wall-clock）
 ├─ 等下一个 VGA 帧首 frame_start（0~16.8ms，平均 8.4ms）
 ├─ auto_restart 1 拍 → capture_ctrl 回 IDLE，captured=0
 ├─ 等下一次触发（walking-1 每 8 点一次：100k≤80µs，20k≤400µs）
 └─ CAPTURE 640 点（6.4/12.8/32ms @100/50/20k）→ DONE captured=1
```

---

## 4. 控制台映射（上板务必看）

| 控制 | 引脚 | 功能 |
|---|---|---|
| S1（五向键下） | R17 | 内置/外部源切换 |
| S2（五向键中） | R15 | 左/中/右触发位置 |
| S3（五向键左） | V1 | 游标左移 |
| S0（五向键右） | R11 | 游标右移 |
| S4（五向键上） | U4 | 采样率 100k→50k→20k 循环 |
| S6 | P15 | 低有效复位（**S6 不改源选择**） |
| **S5** | — | **PROG/擦除，禁用！** |
| sw[7:0] | R1/N4/M4/R2/P2/P3/P4/P5 | 触发字 |
| **DIP 小开关最左第 1 位** | **U3** | 0=单次，1=连续 |
| **DIP 小开关最右第 8 位** | **T5** | `top_merged`：0=宽松，1=严格（旧 top 不用） |

- 拨码：`sw[0]=R1`、`sw[7]=P5`。**以 OSD `TW=` 为准现场核对**（0x80 最高位、0x01 最低位；历史文档曾写反过位序）。
- DIP 块：板上右侧大拨码旁边有个 8 位小黑 DIP，丝印 `SW(7 6 5 4 3 2 1 0)`、引脚 `(U3)(U2)(V2)(V5)(V4)(R3)(T3)(T5)`；**最左第 1 位 = U3 = 官方手册 SW_DIP7**（不是 SW_DIP0，SW_DIP0 是 T5）。ON=1（接通 3.3V），OFF=0（10k 下拉）。`top_merged` 使用 **T5** 做 strict/unstrict 选择。
- J5 外部 8 路：连续奇数脚 15/17/19/21/23/25/27/29 → `ext_in[0..7]` = B11/E15/D15/H16/F15/H14/E17/K13。

### LED 映射（状态灯别再搞混）

| 板上丝印 | 引脚 | 代码信号 |
|---|---|---|
| LD1 组 0 号 | K3 | `led_captured`（captured） |
| LD1 组 1 号 | M1 | `led_capturing`（capturing） |
| LD1 组 2 号 | L1 | `led_hold`（= captured） |
| LD2 组 7~0 号 | F6/G4/G3/J4/H4/J3/J2/K2 | `led[0..7]` = 游标处采样值 |

> `TW=0x10` 的 bit4 对应 **H4**（led[4]），不是 J4（led[3]，0x08）。LED 显示游标处电平，不是拨码镜像。

---

## 5. 资源与时序（见 §0 表格）

- 关键路径：S2 触发位置寄存器 → 显示窗口基址寄存器（offset 运算 → disp_window 帧首锁存）。
- 游标换算 `cursor_x/STEP` 先寄存一拍再送地址，拆长组合链保 WNS。
- DRC / Methodology 均 0（BRAM 地址寄存器已改同步复位，REQP-1840 清零）。

---

## 6. 仿真与上板证据

### 6.1 仿真（7 个回归 tb）

| tb | 覆盖 |
|---|---|
| `tb_top_shift_ram` | 触发对齐、三种触发位置、640 点冻结 |
| `tb_wave_render` | VGA 时序、8 通道渲染、竖线 1px、行首归零 |
| `tb_cursor` | 游标复位 100、短按 ±1、长按连发、0/639 边界 |
| `tb_key` / `tb_key_repeat` | 消抖、长按连发 |
| `tb_top_ext` | 内置捕获 / S1 切外部 / S4 三档 / VGA 文字 / DIP 连续 / S6 保源 / 游标 |
| `tb_top_strict` | 0x0F 永不捕获、0x80 正常捕获 |

命令：`scripts\run_sim.bat`（5 个基础）、`scripts\run_tb_ext.bat`（5 个扩展）。

### 6.2 上板（关键判据）

- 单次：DIP U3=OFF，按 S6 复位 → K3/L1 常亮、画面冻结、橙线显示。
- 连续：DIP U3=ON → K3/L1 周期性闪烁、M1 互补；**用 20 kHz 档验收**（见 §7.3）。
- 档位：S4 循环，OSD `Fs=100/50/20kHz`；外部 20kHz 档 CH0 混叠（Nyquist 现象）。
- strict：拨非 one-hot（如 0x0F）永不触发、画面滚动（`top_strict`；或 `top_merged` 的 T5=1）。

---

## 7. 连续采集上板验证（重点）

### 7.1 为什么用 20 kHz 检验（不是 20 Hz）

K3/L1（captured）灭的时间 = CAPTURE 640 点时间：

| 采样率 | 采集时间 | K3/L1 灭 | 周期 | 频率 |
|---|---|---|---|---|
| 100 kHz | 6.4 ms | 6.4 ms | ≈115 ms | ≈8.7 Hz |
| 50 kHz | 12.8 ms | 12.8 ms | ≈121 ms | ≈8.2 Hz |
| **20 kHz** | **32 ms** | **32 ms** | **≈140 ms** | **≈7.1 Hz** |

100 kHz 档 K3/L1 占空比 ≈94%，6.4ms 的暗几乎看不见（会误判"没工作"）；20 kHz 档灭 32ms（占空比 ≈77%），肉眼清楚。**注意是 20 kHz，不是 20 Hz。**

### 7.2 观察到的现象（与代码一致）

- M1（capturing）每轮亮 ≈32ms；K3/L1 与它互补，每轮灭 ≈32ms。
- J4（led[3]）闪：游标处采样值随窗口起点偏移而变，不是状态灯。
- 波形"跳一格"：见 §10 已知限制。

### 7.3 视频证据

`（本地录屏，未纳入仓库）`
20.87s、1280×720、30fps；OSD 显示 `TW=01 Fs=20kHz`；抽帧对 LED 区域亮度统计可见 ≈7Hz 周期变化（对应 20kHz 档理论 ~140ms）。末段镜头移到开发板，LED 细节略糊，建议补拍 K3/M1/L1 特写。

---

## 8. 实现踩坑与修复（按时间）

| # | 坑 | 修法 |
|---|---|---|
| 1 | XDC 行尾 `#` 注释 → 约束整条失效（Common 17-161），bit 仍能生成 | 注释独立成行；构建后 `findstr CRITICAL` 检查 |
| 2 | 按键极性反（EGO1 通用键按下=1，旧代码按按下=0） | `key_debounce` 加 `PRESS_LEVEL` 参数 + 2 级同步 |
| 3 | 渲染竖线错位/多悬空线（数据晚 2 拍，坐标只打 1 拍） | 坐标/行号/列内偏移打两拍，`sub_d2==1`；tb_render_edge 验证 281/321/601 |
| 4 | 每行错位、画面闪（sub/sidx 未在行首归零） | `pix_x==0` 时 sub/sidx/rd_addr 归零；tb_wave_render bad_line=0 |
| 5 | 中/右触发窗口偏移（offset 误写 320/639 个样点） | offset 改 0/8/15（内置）/0/320/639（外部）样点 |
| 6 | LED 跨两排 + 游标 LED 错位 40 倍 | LED 统一 LD0~LD7；top 里 `cursor_x/STEP` 寄存一拍后送地址 |
| 7 | 复位后"幽灵样点"误触发（只写 639 点） | `capture_ctrl` 加 `started` 门控 |
| 8 | BRAM 异步复位 → REQP-1840 ×20 | 地址相关寄存器改同步复位，DRC 清零 |
| 9 | 烧了旧 bit（改了代码波形不变） | program 脚本加 bit 与源码 mtime 检查 |
| 10 | 时序：`cursor_x/40` 组合链把 WNS 2.856→0.132 | 中间插一级寄存器（LED 晚 25ns，不可见） |
| 11 | **DIP 位号写错**：文档写"SW_DIP0(SW8)=U3" | 实际 U3 = 小 DIP 最左第 1 位 = 官方 SW_DIP7（SW_DIP0 是 T5）；XDC 引脚 U3 没错 |
| 12 | **LED 编号混淆**：把 D15/D14/D13 当按键、把 J4 当状态灯 | D15=K3=captured，D14=M1=capturing，D13=L1=hold；J4=led[3]=游标 bit3 |
| 13 | 100k 档连续模式 K3/L1 "不闪"（占空比 94%） | 用 20k 档验收（灭 32ms） |
| 14 | 连续模式波形"跳一格"闪动 | 单 buffer + 帧首锁存所致（见 §10），非触发错误 |
| 15 | 外部 20/50k 档混叠（Arduino 步进 ~45kHz） | 外部演示固定 100k；档位演示用内置源 |
| 16 | 中/右外部预触发靠环形回绕，首尾跳变 | 已知取舍，外部演示用左触发 |
| 17 | Vivado 不识别中文路径 | 位流/工程放纯英文路径（`build/`、Vivado 工程目录） |

---

## 9. 已知限制与取舍（答辩诚实说）

1. 连续采集是**自动重触发**（冻结 100ms ↔ 重捕一帧），不是实时滚动；刷新率约 7~9Hz 随档位。
2. 单 buffer + 帧首锁存：每次重捕有短暂"跳一格"显示（captured=1 到下一帧首之间用旧 base 读新 RAM）。
3. 中/右触发对外部任意信号靠环形回绕凑预触发，窗口首尾可能跳变（内置 walking-1 640=8×80 无缝）。
   - 本分支 `feat/pretrigger-capture` 已用 1280 深度 + 历史门控修复，见上方分支说明。
4. 两个渲染器 `wave_render`/`wave_render_x` 是近重复副本，可后续合并成单一参数化模块。
5. `tb_top_ext` 的 D 段（连续）是事件等待式断言，未精确检查保持时长/帧首对齐/单次不回绕。

---

## 10. 报告 / 终稿同步状态（**待办**）

- **12-17 游标时间读数 `T=±NNNNNus` 只在工作区 `src\` 实现**，终稿提交目录的 `源代码`、`Vivado工程 imports`、`比特流` 都还是 11 月旧版（15 字符文字、无 T）。
  - 需同步：`text_overlay.v`、`font_rom.v`、`top_ext_core.v`（覆盖终稿两处 src），以及 12-17 的 `build\top_*.bit`。
- 报告 `排版版2.docx` 仍写"连续采集模式已完成仿真验证，上板待测"、"15 个字符 TW=xx Fs=xxxkHz"、"无游标时间读数" → 需改成"上板已验证（20kHz 档 K3/L1 约 7.1Hz 闪烁）"、"26 字符含 T="、去掉"无时间读数"。
- DIP 位号口径统一：`SW_DIP7（U3，小 DIP 最左第 1 位）`，别写 `SW_DIP0（SW8）`。
- §5.2 建议补一条连续采集板级测试记录。

详见 `docs\13-连续采集上板验证与待补充.md` 和 `docs\设计亮点与小巧思.md`。

---

## 11. 构建 / 仿真 / 烧录命令

```cmd
:: 出两个 bit
scripts\build_ext_both.bat
:: 或单个
scripts\build_ext.bat top_unstrict
scripts\build_ext.bat top_merged

:: 仿真
scripts\run_sim.bat        (5 个基础回归)
scripts\run_tb_ext.bat     (tb_top_ext + tb_top_strict + tb_pretrigger + tb_trigger_word + tb_top_merged)

:: 烧录（纯英文路径位流）
scripts\program_ext.bat top_unstrict
```

产物：`build\top_unstrict.bit` / `top_strict.bit` + `top_*_util.rpt/_timing.rpt/_drc.rpt/_methodology.rpt/_build_summary.txt`。

---

## 12. 关键文件位置

- 源码（唯一真源，最终 ext 版）：`src/`（23 个 .v + 3 个 .xdc）+ `sim/wave_ram.v`
- 仿真：`sim/`（7 个交付 tb + `tb_frame.v` 抓图用 + 队友 `top_shift_ram.v`/`wave_ram.v`）
- 位流：`build/top_unstrict.bit`、`top_strict.bit`
- Vivado 工程：本地纯英文路径工程（引用工作区 `src/`）
- 报告源：设计报告正文（Word/PDF，未纳入仓库）
- 板子标注图：`docs/fig/board_dip0_location.png`

---

## 13. 术语速查

| 术语 | 含义 |
|---|---|
| TW | 8 位触发字（`trigger_word`） |
| 样点 | 某时刻 8 路的 1 个 8 位快照 |
| shift_en / sample_en | 采样节拍单拍使能 |
| A | 触发样点写入时的 `wr_addr` |
| start_addr | 显示窗口第 0 列对应缓存地址 |
| trig_px | 触发列 0/320/639 |
| cursor_x / cursor_samp | 游标像素列 / 游标样点号 |
| captured / hold | 采满冻结（hold 与 captured 同源） |
| use_ext | 1=外部源，0=内置源 |
| frame_start | `pix_en && pix_x==0 && pix_y==0`，每帧 1 拍 |
