@echo off
REM Start the API on Windows (after setup, see README). Double-click or run from the backend folder.
if not exist .venv\Scripts\activate.bat (
  echo Run setup first: python -m venv .venv ^&^& .venv\Scripts\pip install -r requirements.txt
  exit /b 1
)
call .venv\Scripts\activate.bat
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
