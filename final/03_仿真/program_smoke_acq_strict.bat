@echo off
REM =====================================================================
REM program_smoke_acq_strict.bat -- program the STRICT smoke_acq bit
REM   usage:  program_smoke_acq_strict.bat [force]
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

if defined KILL (
    echo == force: stopping stale hw_server / cs_server
    taskkill /F /IM hw_server.exe >nul 2>&1
    taskkill /F /IM cs_server.exe >nul 2>&1
    ping -n 3 127.0.0.1 >nul
)
pushd "%~dp0"
if not exist build_acq_strict mkdir build_acq_strict
echo == program smoke\build_acq_strict\top_smoke_acq_strict.bit
call vivado -mode batch -source "%~dp0program_smoke_acq_strict.tcl" -nojournal -log "build_acq_strict\vivado_program.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC%) else (echo [OK] smoke_acq_strict programmed)
exit /b %RC%
