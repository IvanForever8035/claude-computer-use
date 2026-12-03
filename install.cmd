@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -File "%~dp0install.ps1" %*
set "installExit=%ERRORLEVEL%"
if "%~1"=="" pause
exit /b %installExit%
