# ====================================================================
# top_smoke_ext_extra.xdc —— top_smoke_ext 的"新增端口"约束
# --------------------------------------------------------------------
# 用法：和 src\EGO1.xdc 一起加进约束集（基础端口沿用 EGO1.xdc，
#       这里只约束 top_smoke_ext 多出来的 ext_in / key_src）。
#
# 引脚来源：EGo1 用户手册 v1.1 §14（J5 扩展 IO 表，2×18 排针）。
#   取 J5 的 [15,17,19,21,23,25,27,29] 八个连续奇数脚做外部输入，
#   它们全在同一排，杜邦线一排插过去就好。依次对应 ext_in[0..7]：
#     15->B11  17->E15  19->D15  21->H16
#     23->F15  25->H14  27->E17  29->K13
#   ⚠ 接线前请用万用表/手册确认 J5 脚位，别接错。
#   ⚠ 外部信号只能 3.3V；Arduino 5V 输出必须分压（1k+2k）。
# ====================================================================

# J5 扩展 IO：外部 8 路输入（3.3V LVCMOS，连续奇数脚）
set_property -dict {PACKAGE_PIN B11 IOSTANDARD LVCMOS33} [get_ports {ext_in[0]}]
set_property -dict {PACKAGE_PIN E15 IOSTANDARD LVCMOS33} [get_ports {ext_in[1]}]
set_property -dict {PACKAGE_PIN D15 IOSTANDARD LVCMOS33} [get_ports {ext_in[2]}]
set_property -dict {PACKAGE_PIN H16 IOSTANDARD LVCMOS33} [get_ports {ext_in[3]}]
set_property -dict {PACKAGE_PIN F15 IOSTANDARD LVCMOS33} [get_ports {ext_in[4]}]
set_property -dict {PACKAGE_PIN H14 IOSTANDARD LVCMOS33} [get_ports {ext_in[5]}]
set_property -dict {PACKAGE_PIN E17 IOSTANDARD LVCMOS33} [get_ports {ext_in[6]}]
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports {ext_in[7]}]

# 源切换按键 S1（下），R17
set_property -dict {PACKAGE_PIN R17 IOSTANDARD LVCMOS33} [get_ports key_src]

# 外部输入/按键都是异步信号，和 100MHz 无固定相位 → 声明 false path
set_false_path -from [get_ports {ext_in[*]}]
set_false_path -from [get_ports key_src]
