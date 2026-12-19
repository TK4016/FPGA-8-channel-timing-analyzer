# =====================================================================
# build_ext.tcl -- build top_strict / top_unstrict / top_merged bitstreams
# ---------------------------------------------------------------------
# Usage : vivado -mode batch -source build_ext.tcl -tclargs top_strict
#         (or run scripts\build_ext.bat top_strict|top_unstrict|top_merged)
# Output under build\:
#     <top>.bit, <top>_util.rpt, <top>_timing.rpt,
#     <top>_drc.rpt, <top>_methodology.rpt, <top>_build_summary.txt
#
# Sources: src\ (old modules untouched + new ext modules) + sim\wave_ram.v
# Constraints: src\EGO1.xdc + src\top_ext_extra.xdc (+ top_merged_extra.xdc for top_merged)
# Keep this file ASCII-only.
# =====================================================================

set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set sim_dir    [file join $root sim]
set out_dir    [file join $root build]

set top_name "top_unstrict"
if {[llength $argv] > 0} {
    set top_name [lindex $argv 0]
}
if {$top_name ni {top_strict top_unstrict top_merged}} {
    puts "!! unknown top '$top_name' (expect top_strict / top_unstrict / top_merged)"
    exit 1
}

set proj_dir [file join $out_dir vivado_$top_name]
set part "xc7a35tcsg324-1"

file mkdir $out_dir
puts "== build $top_name -> $out_dir/$top_name.bit"

create_project -force ${top_name}_proj $proj_dir -part $part

set rtl [list \
    [file join $src_dir shift_gen.v] \
    [file join $src_dir trigger_compare.v] \
    [file join $src_dir capture_ctrl.v] \
    [file join $src_dir key_debounce.v] \
    [file join $src_dir key_repeat.v] \
    [file join $src_dir trigger_word.v] \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $src_dir wave_render_x.v] \
    [file join $src_dir cursor_ctrl.v] \
    [file join $src_dir disp_window.v] \
    [file join $src_dir input_sync.v] \
    [file join $src_dir clk_gear.v] \
    [file join $src_dir shift_gen_sel.v] \
    [file join $src_dir auto_rearm.v] \
    [file join $src_dir src_select.v] \
    [file join $src_dir text_overlay.v] \
    [file join $src_dir font_rom.v] \
    [file join $src_dir text_overlay_freq.v] \
    [file join $src_dir font_rom_freq.v] \
    [file join $src_dir freq_measure.v] \
    [file join $src_dir top_ext_core.v] \
    [file join $src_dir top_strict.v] \
    [file join $src_dir top_unstrict.v] \
    [file join $src_dir top_merged.v] \
    [file join $sim_dir wave_ram.v] ]

add_files -norecurse $rtl
set constr_files [list \
    [file join $src_dir EGO1.xdc] \
    [file join $src_dir top_ext_extra.xdc] ]
if {$top_name eq "top_merged"} {
    lappend constr_files [file join $src_dir top_merged_extra.xdc]
}
add_files -fileset constrs_1 -norecurse $constr_files

puts "== synth / impl / bitstream (a few minutes)"
synth_design -top $top_name -part $part
opt_design
place_design
route_design
write_bitstream -force [file join $out_dir ${top_name}.bit]

report_utilization -file [file join $out_dir ${top_name}_util.rpt]
report_utilization -hierarchical -hierarchical_depth 3 \
                   -file [file join $out_dir ${top_name}_util_hier.rpt]
report_timing_summary -file [file join $out_dir ${top_name}_timing.rpt] \
                      -delay_type max -max_paths 10
report_drc -file [file join $out_dir ${top_name}_drc.rpt]
report_methodology -file [file join $out_dir ${top_name}_methodology.rpt]

set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
set whs [get_property SLACK [get_timing_paths -delay_type min -max_paths 1 -nworst 1]]
set fp [open [file join $out_dir ${top_name}_build_summary.txt] w]
puts $fp "top      = $top_name"
puts $fp "part     = $part"
puts $fp "WNS(ns)  = $wns"
puts $fp "WHS(ns)  = $whs"
puts $fp "bit      = [file join $out_dir ${top_name}.bit]"
close $fp

puts "== done: $top_name  WNS=$wns  WHS=$whs"
