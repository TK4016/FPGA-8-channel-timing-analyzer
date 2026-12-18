@echo off
REM =====================================================================
REM kill_hw.bat -- remove a "phantom" JTAG target by restarting hw_server
REM
REM   A phantom target is not a file: it lives in the memory of
REM   hw_server.exe. After the USB-JTAG cable was unplugged (or a Vivado
REM   crashed), that process keeps advertising a target that is gone, so
REM   connect_hw_server fails with
REM       [Labtoolstcl 44-494] There is no active target available ...
REM       Targets(s) ", jsn-tul-1234-tulA" may be locked by another hw_server
REM   The only way to clear it is to end that process; the next Vivado
REM   run starts a fresh hw_server that rescans the USB bus.
REM
REM   usage:  kill_hw.bat        (also called by program*.bat force)
REM
REM   Keep this file CRLF + pure ASCII.
REM =====================================================================
setlocal
echo == hw_server / cs_server: stopping
taskkill /F /IM hw_server.exe >nul 2>&1
taskkill /F /IM cs_server.exe >nul 2>&1
ping -n 3 127.0.0.1 >nul

netstat -ano | findstr ":3121" | findstr "LISTENING" >nul
if errorlevel 1 (
    echo    port 3121 : free - the next program run starts a fresh hw_server
    exit /b 0
)

echo    port 3121 : still held by:
netstat -ano | findstr ":3121" | findstr "LISTENING"
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":3121" ^| findstr "LISTENING"') do echo    admin cmd: taskkill /F /PID %%p
echo    needs an administrator cmd, or: Task Manager ^> Details ^> end hw_server.exe
exit /b 0
