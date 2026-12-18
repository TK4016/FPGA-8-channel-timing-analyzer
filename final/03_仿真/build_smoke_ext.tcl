# =====================================================================
# build_smoke_ext.tcl -- top_smoke_ext -> smoke\build_ext\top_smoke_ext.bit
# ---------------------------------------------------------------------
# Reuses existing src\ modules (UNCHANGED) + src_extra\input_sync.v
# + sim\wave_ram.v + the new smoke\top_smoke_ext.v.
# Constraints: src\EGO1.xdc (base ports) + smoke\top_smoke_ext_extra.xdc.
# Keep this file ASCII-only (Vivado batch mode prints non-ASCII as mojibake).
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set sim_dir    [file join $root sim]
set extra_dir  [file join $root src_extra]
set out_dir    [file join $script_dir build_ext]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== create project: $proj_dir"
create_project -force top_smoke_ext_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir shift_gen.v] \
    [file join $src_dir trigger_compare.v] \
    [file join $src_dir capture_ctrl.v] \
    [file join $src_dir key_debounce.v] \
    [file join $src_dir key_repeat.v] \
    [file join $src_dir trigger_word.v] \
    [file join $script_dir disp_window.v] \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $src_dir cursor_ctrl.v] \
    [file join $extra_dir input_sync.v] \
    [file join $sim_dir wave_ram.v] \
    [file join $script_dir wave_render_x.v] \
    [file join $script_dir top_smoke_ext.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list \
    [file join $src_dir EGO1.xdc] \
    [file join $script_dir top_smoke_ext_extra.xdc] ]

puts "== synth / impl / bitstream"
synth_design -top top_smoke_ext -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir top_smoke_ext.bit]

report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
puts "== done, WNS = $wns ns, bit = [file join $out_dir top_smoke_ext.bit]"
