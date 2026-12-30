@echo off
chcp 65001 >nul
title Port Detector
set "PSEXE=powershell.exe"
where pwsh >nul 2>&1
if not errorlevel 1 set "PSEXE=pwsh.exe"
for %%F in ("%~dp0*.ps1") do "%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%%~fF" %*
if errorlevel 1 pause