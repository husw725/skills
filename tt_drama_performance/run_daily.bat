@echo off
setlocal
rem TikTok Drama Daily Report - scheduled task entry (configured separately after migration)
cd /d "%~dp0" || exit /b 1
if exist ".collection-disabled" (
  echo This copy is retired. Use the destination computer only.
  exit /b 5
)
rem force UTF-8 so Chinese log lines are not written as GBK (mojibake in editors)
set PYTHONUTF8=1
if not exist config.json exit /b 1
if not exist .venv\Scripts\python.exe exit /b 1
.venv\Scripts\python.exe -u daily_update.py >> daily_update.log 2>&1
exit /b %ERRORLEVEL%
