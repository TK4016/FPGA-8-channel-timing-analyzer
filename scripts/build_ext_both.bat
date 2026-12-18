@echo off
REM build_ext_both.bat -- build top_strict.bit and top_unstrict.bit
REM Keep this file CRLF + pure ASCII.
call "%~dp0build_ext.bat" top_strict
if errorlevel 1 exit /b 1
call "%~dp0build_ext.bat" top_unstrict
if errorlevel 1 exit /b 1
echo [OK] both bitstreams built
