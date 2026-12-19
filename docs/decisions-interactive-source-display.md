# 决策记录：外部信号交互 + 显示界面优化

> 用途：grill 过程中逐条记录「结论 + 理由」，另列待定问题。
> 背景：工作区副本已实现触发时间文字显示、连续采集（上板验证）。现在想新增两个方向：
> ① Arduino 外部信号源增加交互性；② 优化 VGA 显示界面。
> 强度：细问。

## 已确定

- **D1｜范围与顺序**：① 和 ② 都做，先 ①（Arduino 交互）后 ②（显示美化）。
  理由：① 改动小、上板易验证；② 要动 wave_render 渲染流水线、有回归 tb 保护但风险更高。
- **D2｜目的与完成标准**：以「比赛发挥项 / 答辩要讲」为准。
  理由：完成标准 = 能写进报告、经得起评委追问、可复现、有数据支撑；纯装饰性改动得分低。
- **D5｜交互终端**：Arduino 串口监视器（115200）。
  理由：已有心跳，现场用 IDE 敲命令最省事，无需额外脚本依赖。
- **D6｜「预设线路」= 预设几种波形模式**（计数器阶梯 / 走马灯 / 单路方波等）+ 另加一条频率命令。
  理由：比单纯频率档更丰富，更能展示「外部信号源可编程」。
- **D7｜改动落点**：必须落在「新分支/新文件」，**不动已上板验证的主文件**（`top_unstrict`/`top_strict`/`top_ext_core`/`wave_render*` 等）。
  理由：主文件已上板验证、回归风险高；沿用 docs/09 的「另起独立顶层、不改旧模块」约定。
  注意：当前工作区与原工程目录都**不是 git 仓库**，需先确认「branch」的具体机制（见 D7-机制）。
- **D3｜FPGA 联动**：**③ FPGA 自测频 + 显示 `Fin=xxxxxHz`**。
  理由：真·测量、比「显示 Arduino 报的数」更硬，可当新发挥项；不接线、不改 Arduino，风险集中在 FPGA 单侧。
  最终实现：不用采样点测频，改用 **100MHz 时钟 + 100ms 闸门**数 CH0 上升沿（分辨率 10Hz，CH0≈22.5kHz 时误差约 0.04%），
  双 dabble 转 5 位 BCD 显示；`tb_freq_measure` 验证 25kHz → 25000。
- **D7-机制｜branch 落地**：`git init` 建真分支 + 建 GitHub 仓库提交推送。
  理由：用户指定；需要先做一次基线提交（配 `.gitignore` 排除 build/sim 产物）+ GitHub 认证（gh 或 token）。

## 待定问题

- D4：显示「美观」的方向——用户「再想想 / 有参考图」，暂缓，不阻塞方向 ①。

## 实现进展（2026-12-18 / 12-19）

- Arduino 交互版：`arduino_interactive/arduino_interactive.ino`（命令 `help/list/mode/freq/step/status`，模式 `counter/walking/lfsr/square`），未改动原 `arduino_signal_source`。
- FPGA 频率测量：`src/freq_measure.v`、`src/text_overlay_freq.v`、`src/font_rom_freq.v`；`sim/tb_freq_measure.v` 已 PASS。
- 2026-12-19：基于 `feat/pretrigger-capture`（1280 深缓存 + `top_merged`）新建 `feat/merged-interactive-freq`，
  合入交互式信号源 + 测频，并把 `freq_measure` + `text_overlay_freq` 直接接入新的 `top_ext_core`；
  `top_merged` / `top_strict` / `top_unstrict` 自动带 `Fin=`；原临时 `top_freq`/`top_ext_freq` 与 `build_freq`/`program_freq` 已删除，
  构建/烧录复用 `scripts/build_ext.bat top_merged` / `program_ext.bat top_merged`。

## 已查清的事实（无需再问用户）

- Arduino 现状（`arduino_signal_source/arduino_signal_source.ino`）：8 位二进制计数器阶梯 1:2:4:8:16:32:64:128，
  `STEP_US=20` 固定、115200 波特、每秒心跳，**只有单向输出、不读串口输入**。
- FPGA 端：采样率 20/50/100 kHz 由 S4 切换；Arduino→FPGA 只有 8 根并行信号线（J5），**无 UART 回传通道**；
  FPGA 屏显示触发时间与采样率档位，不知道外部实际频率。
- 显示：640×480@60，RGB444（12 位/4096 色）；8 行方波各占 60 行，高线 row=12、低线 row=42；渲染在 4 拍像素流水线内完成，
  有回归 tb（`tb_wave_render`、`tb_render_edge`）保护。
- **外部源限制（影响 ① 的自由选频）**：外部模式固定 100 kHz 采样（`docs/09` §7.1），Arduino 步进约 45 kHz，
  20/50 kHz 采样会混叠 → 「自由选频」必须有上限约束（CH0 < 50 kHz 左右）。
- **屏上文字限制（影响 ② 的美观）**：FPGA 字库是 16×16 ASCII（`font_rom`），屏上文字只能用 ASCII 字形（如 `CH0..CH7`、`Fin=`），
  中文/图标需扩展字库；网格线、通道标签、状态栏属于逐像素画，不占字库。
