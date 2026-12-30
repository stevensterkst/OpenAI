@echo off
setlocal
title SCRCPY Wireless Phones
for %%I in ("%~dp0.") do set "ROOT=%%~fI"
set "POWERSHELL=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

echo.
echo ==========================================================
echo             SCRCPY WIRELESS PHONE LAUNCHER
echo ==========================================================
echo.
echo Launcher folder: "%ROOT%"
echo.

if not exist "%POWERSHELL%" (
    echo ERROR: Windows PowerShell was not found:
    echo "%POWERSHELL%"
    goto :failed
)
if not exist "%ROOT%\scrcpy-launcher.ps1" (
    echo ERROR: scrcpy-launcher.ps1 was not found:
    echo "%ROOT%\scrcpy-launcher.ps1"
    goto :failed
)

"%POWERSHELL%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\scrcpy-launcher.ps1" -Root "%ROOT%"
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" echo Launcher returned error code %RC%.
echo Diagnostic log folder: "%LOCALAPPDATA%\SSMobileView"
echo.
echo Press any key to close this window.
pause >nul
exit /b %RC%

:failed
echo.
echo The launcher did not start. The window is being kept open for diagnosis.
echo.
pause
exit /b 1
