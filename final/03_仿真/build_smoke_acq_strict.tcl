# =====================================================================
# build_smoke_acq_strict.tcl -- top_smoke_acq_strict -> smoke\build_acq_strict\
# ---------------------------------------------------------------------
# 与 build_smoke_acq.tcl 同一套源文件（top_smoke_acq.v 里含两个模块），
# 只是顶层换成 top_smoke_acq_strict（STRICT=1，不加 one-hot 容错）。
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set sim_dir    [file join $root sim]
set out_dir    [file join $script_dir build_acq_strict]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_acq_strict_proj $proj_dir -part $part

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

puts "== synth / impl / bitstream (STRICT)"
synth_design -top top_smoke_acq_strict -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke_acq_strict.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke_acq_strict.bit]"
