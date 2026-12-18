# =====================================================================
# program_smoke_led.tcl -- download smoke\build_led\top_smoke_led.bit
# Usage : smoke\program_smoke_led.bat [force]
# =====================================================================
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir hw_program_common.tcl]

hw_program_bit [file join $script_dir build_led top_smoke_led.bit]
