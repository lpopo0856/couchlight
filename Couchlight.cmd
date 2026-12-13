@echo off
rem SPDX-License-Identifier: GPL-3.0-or-later
rem Double-click to open Couchlight. Finds PowerShell 7.4+ and starts the control panel.
setlocal
set "PS="
for %%P in (pwsh.exe) do set "PS=%%~$PATH:P"
if not defined PS if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "PS=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not defined PS if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe" set "PS=%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe"
if defined PS (
  "%PS%" -NoLogo -NoProfile -Command "exit [int]($PSVersionTable.PSVersion -lt [version]'7.4')"
  if errorlevel 1 set "PS="
)
if not defined PS goto :needpwsh
start "" "%PS%" -NoLogo -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Couchlight.ps1" ui
exit /b 0

:needpwsh
echo.
echo  Couchlight needs PowerShell 7.4 or later.
echo  It is a free Microsoft download: https://aka.ms/powershell
echo.
choice /c YN /m " Install it now with winget"
if errorlevel 2 exit /b 1
winget install --id Microsoft.PowerShell --source winget --accept-package-agreements
echo.
echo  When the installation finishes, open this file again.
pause
exit /b 1
