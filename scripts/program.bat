@echo off
REM =====================================================================
REM program.bat -- program build\top.bit into the EGO1 (calls program.tcl)
REM
REM   usage:  program.bat          normal run
REM           program.bat force    kill a stale hw_server / cs_server first
REM
REM   Keep this file CRLF + pure ASCII: cmd.exe mis-parses a LF-only .bat
REM   that contains UTF-8 CJK text and then runs a garbage token ("e.bat").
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

if defined KILL call "%~dp0kill_hw.bat"

pushd "%~dp0.."
if not exist build mkdir build
echo == program build\top.bit
call vivado -mode batch -source "%~dp0program.tcl" -nojournal -log "build\vivado_program.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see build\vivado_program.log) else (echo [OK] programmed)
exit /b %RC%
