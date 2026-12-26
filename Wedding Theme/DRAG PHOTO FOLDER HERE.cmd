@echo off
rem Drag a folder of photos onto this file. Edited copies go into a "Golden Wedding" folder inside it.
if "%~1"=="" (
  echo Drag a folder of photos onto this file.
  pause
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Apply-GoldenWedding.ps1" -In "%~1"
pause
