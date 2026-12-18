@echo off
REM build_smoke_acq.bat -- build top_smoke_acq bit (own output dir smoke\build_acq)
REM Keep this file CRLF + pure ASCII (see build_smoke.bat for why).
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build_acq mkdir build_acq
echo == run Vivado batch (smoke_acq)
call vivado -mode batch -source "%~dp0build_smoke_acq.tcl" -nojournal -log "build_acq\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_acq\vivado.log) else (echo [OK] smoke\build_acq\top_smoke_acq.bit)
exit /b %RC%
