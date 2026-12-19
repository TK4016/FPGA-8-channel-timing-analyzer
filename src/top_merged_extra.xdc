# ====================================================================
# top_merged_extra.xdc —— 合并版 top_merged 的新增引脚
# --------------------------------------------------------------------
# 小 DIP 块最右第 8 位 T5（官方手册 SW_DIP0，丝印 SW0 一侧）：
#   strict_dip = 0 : 宽松（非 one-hot 回落 0x80）
#   strict_dip = 1 : 严格（非 one-hot 原样比较）
# T5 在旧版里未使用；U3 仍是 dip_cont（单次/连续）。
# 这个文件只给 top_merged 使用，top_strict/top_unstrict 不要加。
# ====================================================================

set_property -dict {PACKAGE_PIN T5 IOSTANDARD LVCMOS33} [get_ports strict_dip]
set_false_path -from [get_ports strict_dip]

# ---- 测频通道选择 3 位：V4=bit2(MSB)，R3=bit1，T3=bit0(LSB)；ON=1 ----
set_property -dict {PACKAGE_PIN V4 IOSTANDARD LVCMOS33} [get_ports {freq_sel[2]}]
set_property -dict {PACKAGE_PIN R3 IOSTANDARD LVCMOS33} [get_ports {freq_sel[1]}]
set_property -dict {PACKAGE_PIN T3 IOSTANDARD LVCMOS33} [get_ports {freq_sel[0]}]
set_false_path -from [get_ports {freq_sel[*]}]
