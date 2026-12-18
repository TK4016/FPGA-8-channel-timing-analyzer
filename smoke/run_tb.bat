@echo off
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_smoke "..\src\vga_timing.v" "..\src\wave_render.v" "top_smoke.v" "tb_top_smoke.v"
echo === xelab ===
call xelab -debug typical -s snap_smoke work_smoke.tb_top_smoke
echo === xsim ===
call xsim snap_smoke -runall
echo === DONE ===
