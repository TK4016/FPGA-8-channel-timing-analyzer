@echo off
REM build_smoke_acq_strict.bat -- build the STRICT (no one-hot fallback) bit
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build_acq_strict mkdir build_acq_strict
echo == run Vivado batch (smoke_acq_strict)
call vivado -mode batch -source "%~dp0build_smoke_acq_strict.tcl" -nojournal -log "build_acq_strict\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_acq_strict\vivado.log) else (echo [OK] smoke\build_acq_strict\top_smoke_acq_strict.bit)
exit /b %RC%
