@echo off
rem Double-click to open the photo editor, or drag photos or a photo folder onto this file.
start "" conhost.exe --headless powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Photo-Editor.ps1" -NoConsole %*
