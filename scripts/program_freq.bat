@echo off
REM program_freq.bat -- program build\top_freq.bit
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
pushd "%~dp0.."
if not exist build mkdir build
echo == program top_freq
call vivado -mode batch -source "%~dp0program_freq.tcl" -tclargs top_freq -nojournal -log "build\program_top_freq.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see build\program_top_freq.log) else (echo [OK] top_freq programmed)
exit /b %RC%