# =====================================================================
# program_smoke_acq.tcl -- download smoke\build_acq\top_smoke_acq.bit
# Usage : smoke\program_smoke_acq.bat [force]
#
# Only PROGRAMS an existing bit. If any source is newer than the .bit,
# it aborts and tells you to rebuild (avoid silently flashing old design).
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set bit        [file join $script_dir build_acq top_smoke_acq.bit]

source [file join $script_dir hw_program_common.tcl]

if {![file exists $bit]} {
    error "missing $bit -- run smoke\\build_smoke_acq.bat first"
}

set bit_m [file mtime $bit]
set stale {}
foreach f [list \
        [file join $script_dir top_smoke_acq.v] \
        [file join $root src vga_timing.v] \
        [file join $root src wave_render.v] \
        [file join $root src key_debounce.v] \
        [file join $root src key_repeat.v] \
        [file join $root src cursor_ctrl.v] \
        [file join $root src shift_gen.v] \
        [file join $root src trigger_compare.v] \
        [file join $root src capture_ctrl.v] \
        [file join $root sim top_shift_ram.v] \
        [file join $root sim wave_ram.v] \
        [file join $root src EGO1.xdc] ] {
    if {[file exists $f] && [file mtime $f] > $bit_m} {
        lappend stale $f
    }
}

if {[llength $stale] > 0} {
    puts ""
    puts "!! the bit file is OLDER than these sources:"
    foreach f $stale { puts "     $f" }
    puts "!! bit    : $bit"
    puts "!! fix    : run smoke\\build_smoke_acq.bat, then program again"
    error "stale bitstream -- rebuild first"
}

hw_program_bit $bit
