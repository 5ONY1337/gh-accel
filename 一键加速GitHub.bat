@echo off
setlocal
cd /d "%~dp0"
title GitHub Accel
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0github-accel.ps1" %*
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0github-accel.ps1" -Pause %*
exit /b
