# Arduino 交互式外部信号源（feat 分支新增）

配套代码：`arduino_interactive.ino`。在 `arduino_signal_source` 基础上加了串口命令行交互，
不改动原文件。

## 命令（串口监视器 115200，行末回车）

| 命令 | 作用 |
|---|---|
| `help` / `?` | 打印帮助 |
| `list` / `modes` | 列出可切换的波形模式 |
| `mode counter` | 8 位二进制计数器阶梯（默认，1:2:4:8:16:32:64:128） |
| `mode walking` | 走马灯（循环移位，触发字需 one-hot） |
| `mode lfsr` | 8 位伪随机序列（逻辑分析仪上看像「随机数据」） |
| `mode square` | 单路 CH0 方波，CH1~CH7 恒低 |
| `freq 22000` | 设 CH0 ≈ 22 kHz（自动换算步进，整个阶梯等比缩放） |
| `step 20` | 直接设每步 20 µs（范围 10~5000 µs） |
| `status` | 打印当前模式 / 步进 / CH0 频率 |

## 关键点

- **非阻塞**：命令逐字节读进 32 字节行缓冲，只在换行时才解析；信号节拍几乎不受影响。
- **频率上限**：`step >= 10 µs`（CH0 < 50 kHz），否则 EGO1 100 kHz 采样会混叠；下限 5000 µs（CH0 ~100 Hz）。
- **接线不变**：8 路电阻分压 + 共地 + J5 15/17/19/21/23/25/27/29，见 `arduino_signal_source/README.md`。
- **配 FPGA**：外部模式固定 100 kHz 采样（`top_unstrict`/`top_strict`，S1 切外部）；FPGA 端频率计（`freq_measure`，见 src 新模块）会自测 CH0 并显示 `Fin=xxHz`。
