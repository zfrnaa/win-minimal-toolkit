@echo off
setlocal
:: Ensure Administrator Privileges
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell -Command "Start-Process cmd -ArgumentList '/c """%~f0"""' -Verb RunAs"
    exit /b
)

:: Launch winminimal.ps1 with execution policy bypass
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0winminimal.ps1"
endlocal
