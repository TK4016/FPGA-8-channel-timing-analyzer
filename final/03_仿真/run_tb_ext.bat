@echo off
REM run_tb_ext.bat -- 跑 top_smoke_ext 的 tb（内置源 + 严格模式 + 全 0 保底）
REM Keep this file CRLF + pure ASCII.
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog ===
call xvlog --work work_ext "..\src\vga_timing.v" "wave_render_x.v" "..\src\key_debounce.v" "..\src\key_repeat.v" "..\src\cursor_ctrl.v" "..\src\shift_gen.v" "..\src\trigger_compare.v" "..\src\capture_ctrl.v" "..\src\trigger_word.v" "disp_window.v" "..\src_extra\input_sync.v" "..\sim\wave_ram.v" "top_smoke_ext.v" "tb_top_smoke_ext.v"
echo === xelab ===
call xelab -debug typical -s snap_ext work_ext.tb_top_smoke_ext
echo === xsim ===
call xsim snap_ext -runall
echo === DONE ===
