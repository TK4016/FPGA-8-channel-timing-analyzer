@echo off
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
cd /d "D:\Documents\FPGA02workspace\smoke"
echo === xvlog (FIX: capture_ctrl_fix.v, DEPTH-1) ===
call xvlog --work work_fix "..\src\shift_gen.v" "..\src\trigger_compare.v" "capture_ctrl_fix.v" "..\sim\top_shift_ram.v" "..\sim\wave_ram.v" "tb_acq_dump.v"
echo === xelab ===
call xelab -debug typical -s snap_fix work_fix.tb_acq_dump
echo === xsim ===
call xsim snap_fix -runall
echo === DONE ===
