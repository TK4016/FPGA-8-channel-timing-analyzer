@echo off
REM build_smoke_ext.bat -- build top_smoke_ext bit (own output dir smoke\build_ext)
REM Keep this file CRLF + pure ASCII (see build_smoke.bat for why).
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build_ext mkdir build_ext
echo == run Vivado batch (smoke_ext)
call vivado -mode batch -source "%~dp0build_smoke_ext.tcl" -nojournal -log "build_ext\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_ext\vivado.log) else (echo [OK] smoke\build_ext\top_smoke_ext.bit)
exit /b %RC%
