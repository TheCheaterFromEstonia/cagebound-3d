@echo off
cd /d "%~dp0"
if /I "%~1"=="--check" (
  py board\panel.py --check
  exit /b
)
if /I "%~1"=="--background" (
  start "" /b pythonw.exe board\panel.py --background
  exit /b
)
start "" /b pythonw.exe board\panel.py
