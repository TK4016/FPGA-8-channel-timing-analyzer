@echo off
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_acq_s "..\src\vga_timing.v" "..\src\wave_render.v" "..\src\key_debounce.v" "..\src\key_repeat.v" "..\src\cursor_ctrl.v" "..\src\shift_gen.v" "..\src\trigger_compare.v" "..\src\capture_ctrl.v" "..\sim\top_shift_ram.v" "..\sim\wave_ram.v" "top_smoke_acq.v" "tb_top_smoke_acq_strict.v"
echo === xelab ===
call xelab -debug typical -s snap_acq_s work_acq_s.tb_top_smoke_acq_strict
echo === xsim ===
call xsim snap_acq_s -runall
echo === DONE ===
