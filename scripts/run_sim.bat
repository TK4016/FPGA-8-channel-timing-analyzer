@echo off
REM =====================================================================
REM run_sim.bat -- run all (or one) testbench with xsim
REM Usage  : scripts\run_sim.bat           -> all 5 tb
REM          scripts\run_sim.bat tb_key    -> only that tb
REM Notes  :
REM   - sources come from src\ (ours) + sim\ (Liu's 2 files), so the same
REM     module is never compiled twice
REM   - each tb gets its own work library / snapshot (work_<tb>, snap_<tb>)
REM   - logs are c_<tb>_*.log (never xvlog.log, that name collides)
REM   - a final pass scans every requested tb's log for ">>> PASS", so a
REM     broken flow can never fake a pass
REM Keep this file ASCII-only with CRLF line endings.
REM =====================================================================
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0..\sim"

set SRC=..\src
set RTL=%SRC%\shift_gen.v %SRC%\trigger_compare.v %SRC%\capture_ctrl.v %SRC%\key_debounce.v %SRC%\key_repeat.v %SRC%\trigger_word.v %SRC%\vga_timing.v %SRC%\wave_render.v %SRC%\cursor_ctrl.v %SRC%\top.v top_shift_ram.v wave_ram.v

if "%~1"=="" (set TBS=tb_key tb_key_repeat tb_wave_render tb_top_shift_ram tb_cursor) else (set TBS=%1)

set FAILED=0
for %%T in (%TBS%) do (
    call "%~dp0run_one.bat" %%T
    if errorlevel 1 set FAILED=1
)

echo.
echo ==== result ====
for %%T in (%TBS%) do (
    findstr /C:">>> PASS" c_%%T_xsim.log >nul 2>&1
    if errorlevel 1 (
        echo   [FAIL] %%T
        set FAILED=1
    ) else (
        echo   [PASS] %%T
    )
)

echo.
if %FAILED%==0 (echo ==== ALL PASS ====) else (echo ==== SOME FAILED ====)
popd
exit /b %FAILED%
