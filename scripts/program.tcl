# =====================================================================
# program.tcl -- download build\top.bit into the EGO1 board
# Usage : scripts\program.bat [force]   (run build.bat once before this)
#
# This script only PROGRAMS an existing bit. If any design source is
# newer than build\top.bit it aborts: flashing an old bit and wondering
# why the change "didn't take" is the easiest mistake to make here.
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]
set bit        [file join $root build top.bit]

source [file join $script_dir hw_program_common.tcl]

if {![file exists $bit]} {
    error "cannot find $bit , run scripts\\build.bat first"
}

set bit_m [file mtime $bit]
set stale {}
set srcs [concat \
    [glob -nocomplain -directory [file join $root src] -types f *.v] \
    [glob -nocomplain -directory [file join $root src] -types f *.xdc] \
    [list [file join $root sim top_shift_ram.v] [file join $root sim wave_ram.v]]]
foreach f $srcs {
    if {[file exists $f] && [file mtime $f] > $bit_m} {
        lappend stale $f
    }
}
if {[llength $stale] > 0} {
    puts ""
    puts "!! the bit file is OLDER than these sources:"
    foreach f $stale { puts "     $f" }
    puts "!! bit    : $bit"
    puts "!! fix    : run scripts\\build.bat  (synth+impl+bit), then program again"
    error "stale bitstream -- rebuild first"
}

hw_program_bit $bit
