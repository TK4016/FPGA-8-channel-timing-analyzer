# =====================================================================
# build.tcl -- create project -> synthesis -> implementation -> bitstream
# ---------------------------------------------------------------------
# Usage : scripts\build.bat      (do not double click this .tcl)
# Output (under build\):
#     top.bit            bitstream to program the board
#     utilization.rpt    resource usage
#     timing.rpt         timing report (check WNS >= 0)
#     build_summary.txt  short summary for the report
# Sources:
#     src\  = our 8 .v files + EGO1.xdc
#     sim\  = Liu's top_shift_ram.v / wave_ram.v (UTF-8 copies of his GBK files)
#
# Why a flat flow instead of launch_runs / "Run Implementation"?
#   On this machine launch_runs starts a second vivado child process whose
#   stdio is restricted, so wait_on_run hangs forever. The flat flow below
#   runs everything inside this one process and is equivalent to clicking
#   Run Synthesis -> Run Implementation -> Generate Bitstream in the GUI.
#
# Keep this file ASCII-only: Vivado batch mode prints non-ASCII as mojibake.
# Chinese notes live in the handover markdown file.
# =====================================================================

set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set src_dir    [file join $root src]
set sim_dir    [file join $root sim]
set out_dir    [file join $root build]
set proj_dir   [file join $out_dir vivado]

set part "xc7a35tcsg324-1"

file mkdir $out_dir

puts "== 1/4 create project: $proj_dir (part $part)"
create_project -force timing_analyzer $proj_dir -part $part

# ---- design sources ----
set rtl [list \
    [file join $src_dir shift_gen.v] \
    [file join $src_dir trigger_compare.v] \
    [file join $src_dir capture_ctrl.v] \
    [file join $src_dir key_debounce.v] \
    [file join $src_dir key_repeat.v] \
    [file join $src_dir trigger_word.v] \
    [file join $src_dir vga_timing.v] \
    [file join $src_dir wave_render.v] \
    [file join $src_dir cursor_ctrl.v] \
    [file join $src_dir top.v] \
    [file join $sim_dir top_shift_ram.v] \
    [file join $sim_dir wave_ram.v] ]

add_files -norecurse $rtl
add_files -fileset constrs_1 -norecurse [list [file join $src_dir EGO1.xdc]]

# No set_property top / update_compile_order here on purpose:
# in project mode those emit benign "top can not be validated" CRITICAL
# WARNINGs before the hierarchy is elaborated, while synth_design below
# already passes -top explicitly. The .xpr keeps auto hierarchy mode, which
# picks "top" anyway (it is the only module nobody instantiates).

# ---- synthesis / implementation / bitstream (all in this process) ----
puts "== 2/4 synth / impl / bitstream (Artix-7 35T, a few minutes)"
synth_design -top top -part $part
opt_design
place_design
route_design

puts "== 3/4 write bitstream and reports"
write_bitstream -force [file join $out_dir top.bit]

report_utilization       -file [file join $out_dir utilization.rpt]
# per-module breakdown (which module eats how many LUT/FF/BRAM) -- handy for the report
report_utilization       -hierarchical -hierarchical_depth 3 \
                         -file [file join $out_dir utilization_hier.rpt]
report_timing_summary    -file [file join $out_dir timing.rpt] -delay_type max -max_paths 10
report_clock_utilization -file [file join $out_dir clock_util.rpt]

# ---- DRC / methodology：判断"这些 warning 要不要管"就看这两个报告 ----
#   drc.rpt          : 电气/实现规则（本设计只剩 REQP-1840 之类"知道原因即可"的）
#   methodology.rpt  : 设计方法学检查（TIMING-18 = I/O 没写 delay，已在 EGO1.xdc 里
#                      用 set_false_path 声明为异步，正常应为 0 条）
report_drc         -file [file join $out_dir drc.rpt]
report_methodology -file [file join $out_dir methodology.rpt]

# ---- timing numbers ----
set wns [get_property SLACK [get_timing_paths -delay_type max -max_paths 1 -nworst 1]]
set whs [get_property SLACK [get_timing_paths -delay_type min -max_paths 1 -nworst 1]]

set fh [open [file join $out_dir build_summary.txt] w]
puts $fh "part        : $part"
puts $fh "top         : top"
puts $fh "bitstream   : build/top.bit"
puts $fh "WNS (setup) : $wns ns   (>= 0 means timing met)"
puts $fh "WHS (hold)  : $whs ns"
close $fh

puts "== 4/4 done"
puts "   bit      : [file join $out_dir top.bit]"
puts "   WNS/WHS  : $wns / $whs ns"
puts "   reports  : build/utilization.rpt , build/timing.rpt"
if {$wns < 0} {
    puts "!! WARNING: WNS < 0, timing not met"
}
