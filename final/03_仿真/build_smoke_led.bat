@echo off
REM build_smoke_led.bat -- build top_smoke_led bit (own output dir smoke\build_led)
REM Keep this file CRLF + pure ASCII (see build_smoke.bat for why).
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build_led mkdir build_led
echo == run Vivado batch (smoke_led)
call vivado -mode batch -source "%~dp0build_smoke_led.tcl" -nojournal -log "build_led\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build_led\vivado.log) else (echo [OK] smoke\build_led\top_smoke_led.bit)
exit /b %RC%
