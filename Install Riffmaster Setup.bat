@echo off
rem Double-click me. Asks for admin, then runs the PowerShell script next to this file.
net session >nul 2>&1
if %errorlevel% equ 0 goto run
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
exit /b
:run
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Riffmaster.ps1"
pause
