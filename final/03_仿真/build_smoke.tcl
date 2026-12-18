# =====================================================================
# build_smoke.tcl -- 最小冒烟工程：top_smoke -> smoke\build\top_smoke.bit
# ---------------------------------------------------------------------
# 只用 3 个源文件：src\vga_timing.v + src\wave_render.v + smoke\top_smoke.v
# 约束复用 src\EGO1.xdc（top_smoke 端口与 top 一致）
# 不碰主线 src\ 和队友文件。
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set out_dir    [file join $script_dir build]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $script_dir top_smoke.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list [file join $src_dir EGO1.xdc]]

puts "== synth / impl / bitstream"
synth_design -top top_smoke -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke.bit]"
