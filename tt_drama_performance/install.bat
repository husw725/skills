@echo off
setlocal
cd /d "%~dp0" || exit /b 1
if exist ".collection-disabled" (
  echo This copy is retired. See MIGRATION.md on the destination computer.
  exit /b 5
)
set PYTHONUTF8=1
if not exist ".venv\Scripts\python.exe" (
  python -m venv .venv || exit /b 1
)
.venv\Scripts\python.exe -m pip install -r requirements.txt || exit /b 1
if not exist config.json (
  copy /-Y config.example.json config.json >nul || exit /b 1
)
if not exist "data\v2\latest.json" (
  echo Missing production archive. Restore the project with its data before continuing.
  exit /b 1
)
.venv\Scripts\python.exe daily_update.py --audit || exit /b 1
echo Offline setup complete. No login, publishing or scheduling performed.
echo Read MIGRATION.md before logging in on the destination computer.
exit /b 0
