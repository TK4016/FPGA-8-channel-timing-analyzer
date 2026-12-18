@echo off
REM build_ext.bat [top_strict^|top_unstrict] -- build one ext bitstream
REM Keep this file CRLF + pure ASCII.
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
set TOP=%~1
if "%TOP%"=="" set TOP=top_unstrict
pushd "%~dp0.."
if not exist build mkdir build
echo == build %TOP%
call vivado -mode batch -source "%~dp0build_ext.tcl" -tclargs %TOP% -nojournal -log "build\vivado_%TOP%.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see build\vivado_%TOP%.log) else (echo [OK] build\%TOP%.bit)
exit /b %RC%
