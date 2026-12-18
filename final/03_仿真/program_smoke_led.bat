@echo off
REM =====================================================================
REM program_smoke_led.bat -- program smoke\build_led\top_smoke_led.bit
REM
REM   usage:  program_smoke_led.bat          normal run
REM           program_smoke_led.bat force    kill stale hw_server / cs_server first
REM
REM   Keep this file CRLF + pure ASCII (see program_smoke.bat for why).
REM =====================================================================
setlocal
set "KILL="
if /i "%~1"=="force" set "KILL=1"
set "XIL_SETTINGS=D:\programfiles\Vivado\Vivado\2020.2\settings64.bat"

if not exist "%XIL_SETTINGS%" (
    echo [FAIL] not found: %XIL_SETTINGS%
    exit /b 2
)
call "%XIL_SETTINGS%" >nul 2>&1

if defined KILL call "%~dp0..\scripts\kill_hw.bat"

pushd "%~dp0"
if not exist build_led mkdir build_led
echo == program smoke\build_led\top_smoke_led.bit
call vivado -mode batch -source "%~dp0program_smoke_led.tcl" -nojournal -log "build_led\vivado_program.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_led\vivado_program.log) else (echo [OK] smoke_led programmed)
exit /b %RC%
