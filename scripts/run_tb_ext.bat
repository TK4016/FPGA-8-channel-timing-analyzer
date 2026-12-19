@echo off
REM run_tb_ext.bat -- run tb_top_ext + tb_top_strict + tb_pretrigger + tb_trigger_word + tb_top_merged
REM Keep this file CRLF + pure ASCII.
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0.."
if not exist build\ext_tb mkdir build\ext_tb
echo === xvlog ===
call xvlog --work work_ext_tb src\shift_gen.v src\trigger_compare.v src\capture_ctrl.v src\key_debounce.v src\key_repeat.v src\trigger_word.v src\vga_timing.v src\wave_render.v src\wave_render_x.v src\cursor_ctrl.v src\disp_window.v src\input_sync.v src\clk_gear.v src\shift_gen_sel.v src\auto_rearm.v src\src_select.v src\text_overlay.v src\font_rom.v src\top_ext_core.v src\top_merged.v sim\wave_ram.v sim\tb_top_ext.v sim\tb_top_strict.v sim\tb_pretrigger.v sim\tb_trigger_word.v sim\tb_top_merged.v
if errorlevel 1 exit /b 1
echo === tb_top_ext ===
call xelab -debug typical -s snap_top_ext work_ext_tb.tb_top_ext
if errorlevel 1 exit /b 1
call xsim snap_top_ext -runall > build\ext_tb\tb_top_ext.log 2>&1
type build\ext_tb\tb_top_ext.log | findstr /C:">>> PASS"
if errorlevel 1 (echo [FAIL] tb_top_ext ; see build\ext_tb\tb_top_ext.log & exit /b 1)
echo === tb_top_strict ===
call xelab -debug typical -s snap_top_strict work_ext_tb.tb_top_strict
if errorlevel 1 exit /b 1
call xsim snap_top_strict -runall > build\ext_tb\tb_top_strict.log 2>&1
type build\ext_tb\tb_top_strict.log | findstr /C:">>> PASS"
if errorlevel 1 (echo [FAIL] tb_top_strict ; see build\ext_tb\tb_top_strict.log & exit /b 1)
echo === tb_pretrigger ===
call xelab -debug typical -s snap_pretrigger work_ext_tb.tb_pretrigger
if errorlevel 1 exit /b 1
call xsim snap_pretrigger -runall > build\ext_tb\tb_pretrigger.log 2>&1
type build\ext_tb\tb_pretrigger.log | findstr /C:">>> PASS"
if errorlevel 1 (echo [FAIL] tb_pretrigger ; see build\ext_tb\tb_pretrigger.log & exit /b 1)
echo === tb_trigger_word ===
call xelab -debug typical -s snap_trigger_word work_ext_tb.tb_trigger_word
if errorlevel 1 exit /b 1
call xsim snap_trigger_word -runall > build\ext_tb\tb_trigger_word.log 2>&1
type build\ext_tb\tb_trigger_word.log | findstr /C:">>> PASS"
if errorlevel 1 (echo [FAIL] tb_trigger_word ; see build\ext_tb\tb_trigger_word.log & exit /b 1)
echo === tb_top_merged ===
call xelab -debug typical -s snap_top_merged work_ext_tb.tb_top_merged
if errorlevel 1 exit /b 1
call xsim snap_top_merged -runall > build\ext_tb\tb_top_merged.log 2>&1
type build\ext_tb\tb_top_merged.log | findstr /C:">>> PASS"
if errorlevel 1 (echo [FAIL] tb_top_merged ; see build\ext_tb\tb_top_merged.log & exit /b 1)
popd
echo [OK] all ext testbenches PASS
exit /b 0
