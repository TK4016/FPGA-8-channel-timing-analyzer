@echo off
REM program_ext.bat [top_strict^|top_unstrict^|top_merged] -- program build\<top>.bit
REM Keep this file CRLF + pure ASCII.
setlocal
call "D:\programfiles\Vivado\Vivado\2020.2\settings64.bat" >nul 2>&1
set TOP=%~1
if "%TOP%"=="" set TOP=top_strict
pushd "%~dp0.."
if not exist build mkdir build
echo == program %TOP%
call vivado -mode batch -source "%~dp0program_ext.tcl" -tclargs %TOP% -nojournal -log "build\program_%TOP%.log"
set RC=%ERRORLEVEL%
popd
if %RC% neq 0 (echo [FAIL] rc=%RC% ; see build\program_%TOP%.log) else (echo [OK] %TOP% programmed)
exit /b %RC%
