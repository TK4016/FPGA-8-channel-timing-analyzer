@echo off
REM =====================================================================
REM run_tb_roll.bat -- testbench for top_smoke_roll (5 VGA frames, 1-3 min)
REM Keep this file pure ASCII (Chinese in .bat gets garbled and can even
REM break cmd parsing).
REM =====================================================================
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_roll "..\src\vga_timing.v" "..\src\wave_render.v" "top_smoke_roll.v" "tb_top_smoke_roll.v"
echo === xelab ===
call xelab -debug typical -s snap_roll work_roll.tb_top_smoke_roll
echo === xsim ===
call xsim snap_roll -runall
echo === DONE ===
