# =====================================================================
# program_smoke.tcl -- download smoke\build\top_smoke.bit into the EGO1
# Usage : smoke\program_smoke.bat [force]
#
# NOTE: this script only PROGRAMS an existing bit. If top_smoke.v (or
# vga_timing.v / wave_render.v) is newer than the .bit, it aborts and
# tells you to rebuild -- otherwise you silently flash the old design
# and wonder why nothing changed.
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set bit        [file join $script_dir build top_smoke.bit]

source [file join $script_dir hw_program_common.tcl]

if {![file exists $bit]} {
    error "missing $bit -- run smoke\\build_smoke.bat first"
}

set bit_m [file mtime $bit]
set stale {}
foreach f [list \
        [file join $script_dir top_smoke.v] \
        [file join $root src vga_timing.v] \
        [file join $root src wave_render.v] ] {
    if {[file exists $f] && [file mtime $f] > $bit_m} {
        lappend stale $f
    }
}

if {[llength $stale] > 0} {
    puts ""
    puts "!! the bit file is OLDER than these sources:"
    foreach f $stale { puts "     $f" }
    puts "!! bit    : $bit"
    puts "!! fix    : run smoke\\build_smoke.bat  (synth+impl+bit), then program again"
    error "stale bitstream -- rebuild first"
}

hw_program_bit $bit
