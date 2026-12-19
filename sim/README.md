# sim 目录说明（哪些文件能用、哪些是过期副本）

> 一句话：**设计源码只认 `src\`；`sim\` 只拿 testbench + 队友的两个文件。**
> 这个目录里有一批"同名旧副本"，是早期直接在 sim 里写代码留下的，**不要加进 Vivado 工程**。

> **分支 `feat/pretrigger-capture` 新增**：`tb_pretrigger.v`（1280 缓存真预触发逐点校验）
> 和 `tb_trigger_word.v`（稳定字/过渡门控）。`wave_ram.v` 增加 `AW` 参数，默认仍为
> 640/10；ext 顶层例化 1280/11，基础 `top.v`/`top_shift_ram.v` 不受影响。
>
> **分支 `feat/merged-strict-select` 新增**：`tb_top_merged.v`（T5 运行期切换
> strict/unstrict）；`src\top_merged.v` 是新顶层，`src\top_merged_extra.xdc` 约束 T5。

---

## 1. 两个目录的分工

| 目录 | 放什么 | 谁是真源 |
|---|---|---|
| `src\` | 我们自己写的 8 个 `.v` + `EGO1.xdc` | ✅ **唯一真源**，综合/仿真都从这里取 |
| `sim\` | 4 个回归 tb、1 个专项 tb（`tb_render_edge`）、1 个诊断 tb（`tb_cursor_edge`）、队友的 2 个设计文件、仿真日志/波形快照 | tb 和队友文件有效；**同名旧副本已于 2026-11-19 清理删除** |

---

## 2. 加进 Vivado 工程时，只用这些

**设计源（Design Sources）——10 个：**

```
src\shift_gen.v
src\trigger_compare.v
src\capture_ctrl.v
src\key_debounce.v
src\vga_timing.v
src\wave_render.v
src\cursor_ctrl.v
src\top.v
sim\top_shift_ram.v      ← 队友的，只有这一份
sim\wave_ram.v           ← 队友的，只有这一份
```

**约束（Constraints）：** `src\EGO1.xdc`

**仿真源（Simulation Sources）——按需加：**

```
sim\tb_key.v
sim\tb_wave_render.v
sim\tb_top_shift_ram.v
sim\tb_top.v
sim\tb_render_edge.v     ← 专项：竖线位置（手动跑）
```

> `scripts\build.tcl` 和 `scripts\run_sim.bat` 已经按上面的规则写死了，直接用脚本最稳。

---

## 3. 为什么会有同名文件出现两次

历史原因：最早是在 `sim\` 里写代码、跑 xsim（因为 xsim 的工作目录在这儿），后来把"真源"迁到了 `src\`，但 `sim\` 里的旧副本没删。于是同一个模块在两个目录各有一份。**这些旧副本（连同 `tb_debug.v`/`tb_debug2.v`）已于 2026-11-19 清理删除；下表仅作历史记录。**

**它们不是"两份都要用"，只有 `src\` 那份是有效的。** 而且有几份明显是旧版：

| 文件 | `src\` 版本 | `sim\` 旧副本 | 差异 |
|---|---|---|---|
| `key_debounce.v` | 3428 B（16:06） | 2045 B（01:21） | 旧版没有 `PRESS_LEVEL` 极性参数、没有两级同步 |
| `top.v` | 5942 B（19:50） | 4071 B（01:45） | 旧版没有 `cursor_samp` 打拍（LED 地址错 40 倍 + 时序差） |
| `wave_render.v` | 6554 B（19:59） | 5426 B（01:36） | 旧版只有一级流水线（走马灯会多一条悬空竖线） |
| `shift_gen.v` / `trigger_compare.v` / `capture_ctrl.v` / `cursor_ctrl.v` / `vga_timing.v` | 最新 | 旧 | 内容基本相同，但没必要用旧副本 |

如果误把 `sim\` 的 `top.v` / `wave_render.v` 加进工程，**会把已经修掉的 bug 重新带回来**。

---

## 4. 三件不要做的事

1. **不要把 `src\` 和 `sim\` 的同名 `.v` 同时加进工程**——会报 `module already defined`。
2. **不要把 `sim\top.v`、`sim\wave_render.v`、`sim\key_debounce.v` 等旧副本加进去**——用 `src\` 的。
3. **不要改 `sim\top_shift_ram.v` / `sim\wave_ram.v`**——这是队友的交付件；要改先在 `src\` 复制一份再改，并同步脚本。

---

## 5. 其他文件

| 文件 | 说明 |
|---|---|
| `tb_cursor_edge.v` | 专项诊断：游标/触发线贴最右列 639 时是否被推进消隐（手动跑，不进回归） |
| `c_tb_*_xsim.log` | 5 个 tb 的 PASS 日志（回归证据，报告用，勿删；`scripts\run_sim.bat` 可重生成） |
| `snap_*.wdb` | 5 个 tb 的波形快照（报告截图用，重跑 tb 可重生成） |

> 如果哪天想彻底清爽：把第 3 节表里的旧副本移到 `sim\_legacy\`（或直接删），把队友两个文件移到 `src\` 并改 `build.tcl` / `run_sim.bat` 的路径。**动之前先备份、先跑一遍回归。**
