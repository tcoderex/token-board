@echo off
rem TokenBoard launcher — starts the floating board in the background.
rem Pass launcher switches through, e.g.:  TokenBoard.bat -Close
cd /d "%~dp0"
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0TokenBoard.ps1" %*
