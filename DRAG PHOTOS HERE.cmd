@echo off
rem Drag a photo folder, or one or more photos, onto this file to preview and apply any theme.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Photo-Themes.ps1" %*
pause
