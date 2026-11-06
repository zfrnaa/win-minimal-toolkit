@echo off
setlocal
cd /d "%~dp0"

:: Test for Administrator Privileges
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [winminimal] Elevating permissions to Administrator...
    powershell.exe -NoProfile -Command "Start-Process cmd.exe -ArgumentList '/k cd /d """%~dp0""" && powershell.exe -NoProfile -ExecutionPolicy Bypass -File """%~dp0winminimal.ps1"""' -Verb RunAs"
    exit /b
)

:: Already elevated: run directly
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0winminimal.ps1"
if %errorlevel% neq 0 (
    echo.
    echo Script ended with code %errorlevel%.
    pause
)
endlocal
