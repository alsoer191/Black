@echo off
chcp 65001 >nul
title 本机端口检测
set "PSEXE=powershell"
where pwsh >nul 2>&1 && set "PSEXE=pwsh"
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0端口检测.ps1"
if errorlevel 1 (
    echo.
    echo 端口检测脚本异常退出，请查看上面的错误信息。
    pause
)