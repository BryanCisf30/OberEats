@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Uninstall %*
if not "%OBEREATS_NOPAUSE%"=="1" pause
