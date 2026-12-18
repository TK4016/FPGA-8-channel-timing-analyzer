# =====================================================================
# build_smoke_roll.tcl -- top_smoke_roll -> smoke\build_roll\top_smoke_roll.bit
# ---------------------------------------------------------------------
# 最小滚动版：只用 vga_timing.v + wave_render.v + top_smoke_roll.v
# 约束用 smoke\top_smoke_roll.xdc（24 个端口的精简版）
# Keep this file ASCII-only.
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set out_dir    [file join $script_dir build_roll]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

# ---- 滚动速度由 top_smoke_roll.v 里的 FRAMES_PER_SAMPLE 默认值决定 ----
#   （1 = 60 样点/秒，4 = 15 样点/秒，8 = 7.5 样点/秒）
#   改速度就改那个默认值再重跑本脚本；这里不再用 set_property generic
#   （对 Verilog 顶层参数的覆盖行为不直观，容易以为改了其实没生效）。

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_roll_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $script_dir top_smoke_roll.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list [file join $script_dir top_smoke_roll.xdc]]

# 滚动速度由 top_smoke_roll.v 里 FRAMES_PER_SAMPLE 的**默认值**决定
#   （1 = 60 样点/秒，4 = 15 样点/秒，8 = 7.5 样点/秒）；改速度就改那个默认值。
# 这里不用 set_property generic：对 Verilog 顶层参数的覆盖行为不直观，
# 容易出现"以为改快了、其实没生效"。
puts "== synth / impl / bitstream"
synth_design -top top_smoke_roll -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke_roll.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10
report_drc -file [file join $out_dir drc.rpt]
report_methodology -file [file join $out_dir methodology.rpt]

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke_roll.bit]"
