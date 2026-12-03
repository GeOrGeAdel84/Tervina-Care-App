@echo off
cd /d "%USERPROFILE%\Documents\GitHub\Tervina-Care-App"
if errorlevel 1 (echo Project folder not found & pause & exit /b 1)
if not exist "%USERPROFILE%\tervina_api_url.txt" (echo Missing file %USERPROFILE%\tervina_api_url.txt with the server address & pause & exit /b 1)
set /p API_URL=<"%USERPROFILE%\tervina_api_url.txt"
git pull
cd app
call flutter pub get
call flutter build apk --release --dart-define=API_MODE=real --dart-define=API_BASE_URL=%API_URL%
if errorlevel 1 (echo BUILD FAILED & pause & exit /b 1)
explorer "%CD%\build\app\outputs\flutter-apk"
echo Done
pause
