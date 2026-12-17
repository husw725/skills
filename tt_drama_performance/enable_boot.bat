@echo off
setlocal
cd /d "%~dp0" || exit /b 1
echo TikTok Drama daily report - enable startup before Windows sign-in
echo Approve Windows elevation, then enter the Windows account password in the Windows prompt.
echo Do not use a PIN, TikTok password, or GitHub password.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File ".\scripts\prepare_schedule.ps1" -EnableBoot -TargetComputer "%COMPUTERNAME%"
if errorlevel 1 (
  echo Startup setup incomplete. Check TTDramaDaily and try again when idle.
  pause
  exit /b 1
)
echo TTDramaDaily startup enabled. No Windows desktop sign-in required.
pause
exit /b 0
