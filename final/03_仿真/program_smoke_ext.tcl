# =====================================================================
# program_smoke_ext.tcl -- download smoke\build_ext\top_smoke_ext.bit
# Usage : smoke\program_smoke_ext.bat [force]
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir hw_program_common.tcl]

hw_program_bit [file join $script_dir build_ext top_smoke_ext.bit]
