# ====================================================================
# EGO1.xdc —— 8 通道数字时序分析装置 引脚约束（XC7A35T-1CSG324）
# 引脚来源：EGo1 用户手册 v1.1（e-elements.readthedocs.io/zh/ego1_v1.1/EGo1.html）
#   5.1 按键 / 5.2 开关 / 5.3 LED / 6 VGA 各表
# 极性：时钟/拨码/LED/VGA 均为 LVCMOS33；专用复位键 S6(P15) 低有效；
#       通用按键 S0~S4 默认低电平、按下=高电平（见 key_debounce 的 PRESS_LEVEL）。
# ====================================================================

# ---- 配置 bank 电压（写 bit 时的 DRC 检查要求；EGO1 上 Bank0 是 3.3V）----
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

# ---- 时钟 & 复位 ----
set_property -dict {PACKAGE_PIN P17 IOSTANDARD LVCMOS33} [get_ports clk]
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports rst_n]
create_clock -period 10.000 -name sys_clk [get_ports clk]

# ---- 拨码开关（触发字 TW[7:0]）----
set_property -dict {PACKAGE_PIN R1  IOSTANDARD LVCMOS33} [get_ports {sw[0]}]
set_property -dict {PACKAGE_PIN N4  IOSTANDARD LVCMOS33} [get_ports {sw[1]}]
set_property -dict {PACKAGE_PIN M4  IOSTANDARD LVCMOS33} [get_ports {sw[2]}]
set_property -dict {PACKAGE_PIN R2  IOSTANDARD LVCMOS33} [get_ports {sw[3]}]
set_property -dict {PACKAGE_PIN P2  IOSTANDARD LVCMOS33} [get_ports {sw[4]}]
set_property -dict {PACKAGE_PIN P3  IOSTANDARD LVCMOS33} [get_ports {sw[5]}]
set_property -dict {PACKAGE_PIN P4  IOSTANDARD LVCMOS33} [get_ports {sw[6]}]
set_property -dict {PACKAGE_PIN P5  IOSTANDARD LVCMOS33} [get_ports {sw[7]}]

# ---- 按键（按下=1，高有效）----
# 板上 S0~S4 是五向键：S2 居中、S3 左、S0 右、S1 下、S4 上。
# 按物理位置映射，演示最好记：中间=切触发位置，左/右=移游标。
# 注意：XDC 里命令后面**不能**跟行尾注释（# 会被当成参数报 CRITICAL WARNING），
#       注释必须单独占一行。
# key_mode  = S2 居中 → 触发位置切换
set_property -dict {PACKAGE_PIN R15 IOSTANDARD LVCMOS33} [get_ports key_mode]
# key_left  = S3 左   → 游标左移
set_property -dict {PACKAGE_PIN V1  IOSTANDARD LVCMOS33} [get_ports key_left]
# key_right = S0 右   → 游标右移
set_property -dict {PACKAGE_PIN R11 IOSTANDARD LVCMOS33} [get_ports key_right]

# 旧映射（队友的 xdc 里 mode_pulse 在 S0）：若想沿用，把上面三条换成下面三条
# key_mode = S0(R11), key_left = S1(R17), key_right = S2(R15)
# set_property -dict {PACKAGE_PIN R11 IOSTANDARD LVCMOS33} [get_ports key_mode]
# set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVCMOS33} [get_ports key_left]
# set_property -dict {PACKAGE_PIN R15 IOSTANDARD LVCMOS33} [get_ports key_right]

# ---- 游标 LED（8 个，统一用完整一排 LD0~LD7，别再跨两排）----
# 引脚来源：EGo1 手册 5.3 节，D0~D7 = F6/G4/G3/J4/H4/J3/J2/K2
# 以前用的是 D12/D11/D10/D9/D8/D7/D6/D5，跨了两排（5 个在一排、3 个在另一排），
# 现象就是"只有三个灯 + 另一排几个灯乱亮"。现在 led[0]=D0 ... led[7]=D7。
set_property -dict {PACKAGE_PIN F6  IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN G4  IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN G3  IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN J4  IOSTANDARD LVCMOS33} [get_ports {led[3]}]
set_property -dict {PACKAGE_PIN H4  IOSTANDARD LVCMOS33} [get_ports {led[4]}]
set_property -dict {PACKAGE_PIN J3  IOSTANDARD LVCMOS33} [get_ports {led[5]}]
set_property -dict {PACKAGE_PIN J2  IOSTANDARD LVCMOS33} [get_ports {led[6]}]
set_property -dict {PACKAGE_PIN K2  IOSTANDARD LVCMOS33} [get_ports {led[7]}]

# ---- 状态 LED（在另一排，D15/D14/D13，不是 8 个通道灯）----
# K3=D15 captured，M1=D14 capturing，L1=D13 hold
set_property -dict {PACKAGE_PIN K3  IOSTANDARD LVCMOS33} [get_ports led_captured]
set_property -dict {PACKAGE_PIN M1  IOSTANDARD LVCMOS33} [get_ports led_capturing]
set_property -dict {PACKAGE_PIN L1  IOSTANDARD LVCMOS33} [get_ports led_hold]

# ---- VGA ----
set_property -dict {PACKAGE_PIN D7  IOSTANDARD LVCMOS33} [get_ports vga_hs]
set_property -dict {PACKAGE_PIN C4  IOSTANDARD LVCMOS33} [get_ports vga_vs]
set_property -dict {PACKAGE_PIN F5  IOSTANDARD LVCMOS33} [get_ports {vga_r[0]}]
set_property -dict {PACKAGE_PIN C6  IOSTANDARD LVCMOS33} [get_ports {vga_r[1]}]
set_property -dict {PACKAGE_PIN C5  IOSTANDARD LVCMOS33} [get_ports {vga_r[2]}]
set_property -dict {PACKAGE_PIN B7  IOSTANDARD LVCMOS33} [get_ports {vga_r[3]}]
set_property -dict {PACKAGE_PIN B6  IOSTANDARD LVCMOS33} [get_ports {vga_g[0]}]
set_property -dict {PACKAGE_PIN A6  IOSTANDARD LVCMOS33} [get_ports {vga_g[1]}]
set_property -dict {PACKAGE_PIN A5  IOSTANDARD LVCMOS33} [get_ports {vga_g[2]}]
set_property -dict {PACKAGE_PIN D8  IOSTANDARD LVCMOS33} [get_ports {vga_g[3]}]
set_property -dict {PACKAGE_PIN C7  IOSTANDARD LVCMOS33} [get_ports {vga_b[0]}]
set_property -dict {PACKAGE_PIN E6  IOSTANDARD LVCMOS33} [get_ports {vga_b[1]}]
set_property -dict {PACKAGE_PIN E5  IOSTANDARD LVCMOS33} [get_ports {vga_b[2]}]
set_property -dict {PACKAGE_PIN E7  IOSTANDARD LVCMOS33} [get_ports {vga_b[3]}]

# ====================================================================
# I/O 时序声明：消掉 Methodology 里的 TIMING-18（37 条）
# --------------------------------------------------------------------
# TIMING-18 的意思是"这个端口相对 sys_clk 没写 input/output delay"。
# 本设计这两类端口都不该按"同步接口"约束：
#   1) 输入 sw[7:0] / key_mode / key_left / key_right / rst_n 全是人手操作的
#      异步信号，和 100MHz 时钟没有固定相位关系；代码里已经两级同步
#      （sw 在 trigger_word，按键在 key_debounce），复位是专用异步复位键。
#      给"人手"规定 setup/hold 没有物理意义，硬塞 set_input_delay 只是用假约束
#      骗过报告，所以这里显式声明为 false path（= 工具别再分析这两端的关系）。
#   2) 输出 vga_* / led* 由寄存器直接驱动，接收端是显示器和 LED，没有可分析的
#      建立/保持要求（VGA 显示器自己按行同步采样），同理声明为 false path。
# 若以后真的接"与 sys_clk 同步的外部器件"（例如 J5 接另一块 FPGA），
# 把那几根脚从下面删掉，改成 set_input_delay/set_output_delay 才是正确做法。
# ====================================================================
# 异步人机输入
set_false_path -from [get_ports {sw[*]}]
set_false_path -from [get_ports {key_mode key_left key_right}]
set_false_path -from [get_ports {rst_n}]
# 显示/指示输出
set_false_path -to [get_ports {vga_hs vga_vs vga_r[*] vga_g[*] vga_b[*]}]
set_false_path -to [get_ports {led[*] led_captured led_capturing led_hold}]
