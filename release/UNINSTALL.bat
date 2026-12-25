@echo off
title T Defilade Mods - uninstall
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0defilade-mod.ps1" uninstall %*
set CODE=%ERRORLEVEL%
echo.
if %CODE%==0 (echo Done.) else (echo It was not removed. The reason is above.)
if not defined DFL_NOPAUSE pause
exit /b %CODE%
