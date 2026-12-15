@echo off
setlocal
rem Check login status; if not logged in, opens a browser window for you to log in.
chcp 65001 >nul
set PYTHONUTF8=1
cd /d "%~dp0" || exit /b 1
if exist ".collection-disabled" (
  echo This copy is retired. Use the destination computer only.
  exit /b 5
)
if not exist .venv\Scripts\python.exe (
  echo venv not found - run install.bat first.
  pause & exit /b 1
)
.venv\Scripts\python daily_update.py --login
set "LOGIN_RESULT=%ERRORLEVEL%"
pause
exit /b %LOGIN_RESULT%
