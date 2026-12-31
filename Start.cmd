@echo off
setlocal
pushd "%~dp0" || exit /b 1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File ".\DeadlockDisplay.ps1" -Mode Menu
set "rc=%errorlevel%"
popd
pause
exit /b %rc%
