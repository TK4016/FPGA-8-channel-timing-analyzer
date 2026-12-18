# =====================================================================
# build_smoke_acq.tcl -- top_smoke_acq -> smoke\build_acq\top_smoke_acq.bit
# ---------------------------------------------------------------------
# 源文件 = 显示/交互模块 + 真实采集链路（队友的 top_shift_ram/wave_ram
#          + 我补的 shift_gen/trigger_compare/capture_ctrl）
# 不修改任何 src\ / 队友文件，只 reading。
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set sim_dir    [file join $root sim]
set out_dir    [file join $script_dir build_acq]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_acq_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $src_dir key_debounce.v] \
    [file join $src_dir key_repeat.v] \
    [file join $src_dir cursor_ctrl.v] \
    [file join $src_dir shift_gen.v] \
    [file join $src_dir trigger_compare.v] \
    [file join $src_dir capture_ctrl.v] \
    [file join $sim_dir top_shift_ram.v] \
    [file join $sim_dir wave_ram.v] \
    [file join $script_dir top_smoke_acq.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list [file join $src_dir EGO1.xdc]]

puts "== synth / impl / bitstream"
synth_design -top top_smoke_acq -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke_acq.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke_acq.bit]"
