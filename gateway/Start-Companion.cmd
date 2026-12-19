@echo off
setlocal
cd /d "%~dp0"
set "PYTHONUTF8=1"
if exist "..\tmp\gateway\.venv\Scripts\python.exe" (
  "..\tmp\gateway\.venv\Scripts\python.exe" companion_pc.py
  goto end
)
if not exist ".venv\Scripts\python.exe" (
  echo Preparing the local gateway with Python 3.11+...
  python -m venv .venv || goto end
)
".venv\Scripts\python.exe" -m pip install --disable-pip-version-check -q -r requirements.txt || goto end
".venv\Scripts\python.exe" companion_pc.py
:end
pause
endlocal
