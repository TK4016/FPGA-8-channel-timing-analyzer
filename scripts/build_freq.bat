@echo off
REM build_freq.bat -- build top_freq bitstream
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0.."
if not exist build mkdir build
echo == build top_freq
call vivado -mode batch -source "%~dp0build_freq.tcl" -tclargs top_freq -nojournal -log "build\vivado_top_freq.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see build\vivado_top_freq.log) else (echo [OK] build\top_freq.bit)
exit /b %RC%