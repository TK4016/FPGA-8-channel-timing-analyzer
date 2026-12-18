# =====================================================================
# hw_program_common.tcl -- COMPATIBILITY SHIM (do not add code here)
#
# The real implementation moved to scripts\hw_program_common.tcl so the
# main-line programmer (scripts\program.tcl) and the smoke programmers
# (smoke\program_smoke*.tcl) share ONE copy instead of drifting apart.
#
# This stub exists only because the smoke scripts still source
#     [file join $script_dir hw_program_common.tcl]
# New code should source scripts\hw_program_common.tcl directly.
# =====================================================================
source [file join [file dirname [file normalize [info script]]] .. scripts hw_program_common.tcl]
