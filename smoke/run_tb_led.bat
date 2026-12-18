@echo off
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_led "..\src\vga_timing.v" "..\src\wave_render.v" "..\src\key_debounce.v" "..\src\key_repeat.v" "..\src\cursor_ctrl.v" "top_smoke_led.v" "tb_top_smoke_led.v"
echo === xelab ===
call xelab -debug typical -s snap_led work_led.tb_top_smoke_led
echo === xsim ===
call xsim snap_led -runall
echo === DONE ===
