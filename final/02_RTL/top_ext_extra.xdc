# ====================================================================
# top_ext_extra.xdc —— top_strict / top_unstrict 的新增端口约束
# --------------------------------------------------------------------
# 用法：和 src\EGO1.xdc 一起加进约束集。
#   EGO1.xdc        : clk / rst_n / sw / key_mode,left,right / VGA / LED
#   top_ext_extra   : ext_in[7:0] / key_src / key_clk / dip_cont
#
# 引脚来源：EGo1 用户手册 v1.1 §14（J5 扩展 IO，2×18 排针）
#   取 J5 连续奇数脚 15/17/19/21/23/25/27/29（同一排）：
#     15->B11  17->E15  19->D15  21->H16
#     23->F15  25->H14  27->E17  29->K13
#
# 按键（手册 §5.1）：
#   S4 = U4  五向键“上”   -> key_clk（时钟档位）
#   S1 = R17 五向键“下”   -> key_src（内置/外部）
#   S5 是 PROG/擦除配置专用键，不能当普通 IO 用，别接！
#   S6 = P15 复位（已在 EGO1.xdc 约束为 rst_n）
#
# DIP（手册 §5.2）：
#   SW8 = SW_DIP0 = U3 -> dip_cont（0=单次，1=连续）
# ====================================================================

# ---- J5 外部 8 路输入（3.3V LVCMOS，连续奇数脚）----
set_property -dict {PACKAGE_PIN B11 IOSTANDARD LVCMOS33} [get_ports {ext_in[0]}]
set_property -dict {PACKAGE_PIN E15 IOSTANDARD LVCMOS33} [get_ports {ext_in[1]}]
set_property -dict {PACKAGE_PIN D15 IOSTANDARD LVCMOS33} [get_ports {ext_in[2]}]
set_property -dict {PACKAGE_PIN H16 IOSTANDARD LVCMOS33} [get_ports {ext_in[3]}]
set_property -dict {PACKAGE_PIN F15 IOSTANDARD LVCMOS33} [get_ports {ext_in[4]}]
set_property -dict {PACKAGE_PIN H14 IOSTANDARD LVCMOS33} [get_ports {ext_in[5]}]
set_property -dict {PACKAGE_PIN E17 IOSTANDARD LVCMOS33} [get_ports {ext_in[6]}]
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports {ext_in[7]}]

# ---- S1：内置/外部源切换 ----
set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVCMOS33} [get_ports key_src]

# ---- S4：采样时钟档位 100/50/20 kHz ----
set_property -dict {PACKAGE_PIN U4 IOSTANDARD LVCMOS33} [get_ports key_clk]

# ---- SW_DIP0（丝印 SW8）：0=单次，1=连续 ----
set_property -dict {PACKAGE_PIN U3 IOSTANDARD LVCMOS33} [get_ports dip_cont]

# ---- 这些全是异步人机输入，和 100MHz 无固定相位 ----
set_false_path -from [get_ports {ext_in[*]}]
set_false_path -from [get_ports {key_src key_clk dip_cont}]
