@echo off
rem Drag a folder of photos onto this file. Edited copies go into a "Cinematic Landscape" folder inside it.
if "%~1"=="" (
  echo Drag a folder of photos onto this file.
  pause
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Apply-CinematicLandscape.ps1" -In "%~1"
pause
