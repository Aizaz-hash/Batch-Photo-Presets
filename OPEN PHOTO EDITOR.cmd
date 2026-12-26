@echo off
rem Double-click to open the photo editor, or drag photos or a photo folder onto this file.
start "" powershell -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Photo-Editor.ps1" %*
