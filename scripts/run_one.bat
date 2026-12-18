@echo off
REM =====================================================================
REM run_one.bat -- run ONE testbench (called by run_sim.bat)
REM   %1        : testbench module name, e.g. tb_key
REM   env RTL   : design source file list (set by run_sim.bat)
REM Output      : c_<tb>_xvlog.log / c_<tb>_xelab.log / c_<tb>_xsim.log
REM NOTE: xvlog / xelab / xsim are .bat files themselves, so they MUST be
REM       invoked with "call"; otherwise cmd never returns to this script.
REM Keep this file ASCII-only with CRLF line endings.
REM =====================================================================
set TB=%~1

echo.
echo ===== %TB% =====

call xvlog --work work_%TB% %RTL% %TB%.v > c_%TB%_xvlog.log 2>&1
if errorlevel 1 (
    echo   [FAIL] xvlog compile error, see c_%TB%_xvlog.log
    exit /b 1
)

call xelab -debug typical -s snap_%TB% work_%TB%.%TB% > c_%TB%_xelab.log 2>&1
if errorlevel 1 (
    echo   [FAIL] xelab elaboration error, see c_%TB%_xelab.log
    exit /b 1
)

call xsim snap_%TB% -runall > c_%TB%_xsim.log 2>&1
if errorlevel 1 (
    echo   [FAIL] xsim runtime error, see c_%TB%_xsim.log
    exit /b 1
)

findstr /C:">>>" c_%TB%_xsim.log
exit /b 0
