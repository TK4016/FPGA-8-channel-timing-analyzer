@echo off
REM =====================================================================
REM run_tb_win.bat -- unit testbench for src\disp_window.v (fast, no VGA)
REM Keep this file pure ASCII.
REM =====================================================================
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_win "disp_window.v" "tb_disp_window.v"
echo === xelab ===
call xelab -debug typical -s snap_win work_win.tb_disp_window
echo === xsim ===
call xsim snap_win -runall
echo === DONE ===
