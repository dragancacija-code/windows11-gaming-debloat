@echo off
rem Windows 11 Gaming Debloat launcher - asks for administrator rights and opens the app.
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Win11GamingDebloat.ps1" %*
