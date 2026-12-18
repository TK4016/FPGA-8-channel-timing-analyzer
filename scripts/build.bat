@echo off
REM =====================================================================
REM build.bat -- create project + synthesis + implementation + bitstream
REM Usage : run scripts\build.bat  (or double click)
REM Output: build\top.bit, build\utilization.rpt, build\timing.rpt
REM Note  : keep this file ASCII-only (cmd codepage); see build.tcl for docs
REM =====================================================================
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1

pushd "%~dp0.."
if not exist build mkdir build

echo == run Vivado batch (3-8 min, log: build\vivado.log)
call vivado -mode batch -source "%~dp0build.tcl" -nojournal -log "build\vivado.log"
set RC=%ERRORLEVEL%
popd

echo.
if %RC% neq 0 (
    echo [FAIL] rc=%RC% ; check ERROR lines in build\vivado.log
) else (
    echo [OK]   build\top.bit generated
)
exit /b %RC%
