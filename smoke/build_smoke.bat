@echo off
REM build_smoke.bat -- build the minimal smoke bit (does not touch main build\)
REM Keep this file CRLF + pure ASCII: cmd.exe mis-parses a LF-only .bat
REM containing UTF-8 CJK text (it then runs a garbage token like "e.bat").
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0"
if not exist build mkdir build
echo == run Vivado batch (smoke, 3-8 min)
call vivado -mode batch -source "%~dp0build_smoke.tcl" -nojournal -log "build\vivado.log"
set RC=%ERRORLEVEL%
popd
echo.
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see smoke\build\vivado.log) else (echo [OK] smoke\build\top_smoke.bit)
exit /b %RC%
