# =====================================================================
# build_smoke_led.tcl -- top_smoke_led -> smoke\build_led\top_smoke_led.bit
# ---------------------------------------------------------------------
# 源文件：src\vga_timing.v + src\wave_render.v + src\key_debounce.v
#         + src\cursor_ctrl.v + smoke\top_smoke_led.v
# 约束复用 src\EGO1.xdc（端口与 top 一致）。不碰主线 src\ 和队友文件。
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set out_dir    [file join $script_dir build_led]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_led_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $src_dir key_debounce.v] \
    [file join $src_dir key_repeat.v] \
    [file join $src_dir cursor_ctrl.v] \
    [file join $script_dir top_smoke_led.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list [file join $src_dir EGO1.xdc]]

puts "== synth / impl / bitstream"
synth_design -top top_smoke_led -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke_led.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke_led.bit]"
