# =====================================================================
# program_ext.tcl -- program build\<top>.bit (top_strict / top_unstrict / top_merged)
# Usage : scripts\program_ext.bat top_strict
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
set root       [file normalize [file join $script_dir ..]]

set top_name "top_strict"
if {[llength $argv] > 0} {
    set top_name [lindex $argv 0]
}
if {$top_name ni {top_strict top_unstrict top_merged}} {
    puts "!! unknown top '$top_name' (expect top_strict / top_unstrict / top_merged)"
    exit 1
}

set bit [file join $root build ${top_name}.bit]
source [file join $script_dir hw_program_common.tcl]

if {![file exists $bit]} {
    error "cannot find $bit , run scripts\\build_ext.bat $top_name first"
}

# 防止烧旧 bit：任何 src 源码/约束比 bit 新就中止
set bit_m [file mtime $bit]
set stale {}
set srcs [concat \
    [glob -nocomplain -directory [file join $root src] -types f *.v] \
    [list [file join $root sim wave_ram.v]]]
foreach x {EGO1.xdc top_ext_extra.xdc} {
    lappend srcs [file join $root src $x]
}
if {$top_name eq "top_merged"} {
    lappend srcs [file join $root src top_merged_extra.xdc]
}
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
    puts "!! fix    : rerun scripts\\build_ext.bat $top_name"
    error "stale bitstream -- rebuild first"
}

hw_program_bit $bit
