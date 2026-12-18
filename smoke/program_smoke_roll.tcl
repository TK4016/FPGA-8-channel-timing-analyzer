# =====================================================================
# program_smoke_roll.tcl -- download smoke\build_roll\top_smoke_roll.bit
# Usage : smoke\program_smoke_roll.bat [force]
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir hw_program_common.tcl]

hw_program_bit [file join $script_dir build_roll top_smoke_roll.bit]
