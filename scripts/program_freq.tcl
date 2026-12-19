# =====================================================================
# program_freq.tcl -- program build\top_freq.bit
# Usage : scripts\program_freq.bat
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]

set top_name "top_freq"
if {[llength $argv] > 0} {
    set top_name [lindex $argv 0]
}
if {$top_name ni {top_freq}} {
    puts "!! unknown top '$top_name' (expect top_freq)"
    exit 1
}

set bit [file join $root build ${top_name}.bit]
source [file join $script_dir hw_program_common.tcl]

if {![file exists $bit]} {
    error "cannot find $bit , run scripts\\build_freq.bat first"
}

# 防止烧旧 bit：任何 src 源码/约束比 bit 新就中止
set bit_m [file mtime $bit]
set stale {}
set srcs [concat \
    [glob -nocomplain -directory [file join $root src] -types f *.v] \
    [glob -nocomplain -directory [file join $root src] -types f *.xdc] \
    [list [file join $root sim wave_ram.v]]]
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
    puts "!! fix    : rerun scripts\\build_freq.bat"
    error "stale bitstream -- rebuild first"
}

hw_program_bit $bit