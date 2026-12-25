@echo off
title T Defilade Mods - install
echo Installing T Defilade Mods. Close the game first.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0defilade-mod.ps1" install %*
set CODE=%ERRORLEVEL%
echo.
if %CODE%==0 (echo Done. Start Defilade through Steam as usual.) else (echo It did not install. The reason is above.)
if not defined DFL_NOPAUSE pause
exit /b %CODE%
