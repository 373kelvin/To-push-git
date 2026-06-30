@echo off
cd /d "%~dp0"

if not exist "..\redash\catalog\index.json" (
  echo ERROR: No catalog. Run: python sync_queries.py
  exit /b 1
)

echo Starting PRATHAM DATA dashboard...
python dashboard_server.py
if errorlevel 1 (
  echo.
  echo If python failed, try: py dashboard_server.py
  py dashboard_server.py
)
