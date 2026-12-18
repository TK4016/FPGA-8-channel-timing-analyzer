@echo off
REM =====================================================================
REM program_smoke.bat -- program smoke\build\top_smoke.bit into the EGO1
REM   smoke bit only; build\top.bit (main line) is NOT touched
REM
REM   usage:  program_smoke.bat          normal run
REM           program_smoke.bat force    kill stale hw_server / cs_server first
REM
REM   Keep this file CRLF + pure ASCII. cmd.exe mis-parses a LF-only .bat
REM   that contains UTF-8 CJK text and then tries to run a garbage token
REM   ("e.bat") before Vivado even starts.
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
if not exist build mkdir build
echo == program smoke\build\top_smoke.bit
call vivado -mode batch -source "%~dp0program_smoke.tcl" -nojournal -log "build\vivado_program.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build\vivado_program.log) else (echo [OK] smoke programmed)
exit /b %RC%
