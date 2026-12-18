@echo off
REM =====================================================================
REM build_smoke_roll.bat -- build smoke\build_roll\top_smoke_roll.bit
REM   usage: build_smoke_roll.bat
REM Keep this file ASCII-only.
REM =====================================================================
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build_roll mkdir build_roll
echo == run Vivado batch (smoke_roll)
call vivado -mode batch -source "%~dp0build_smoke_roll.tcl" -nojournal -log "build_roll\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_roll\vivado.log) else (echo [OK] smoke\build_roll\top_smoke_roll.bit)
exit /b %RC%
