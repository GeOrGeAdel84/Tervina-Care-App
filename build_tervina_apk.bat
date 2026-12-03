@echo off
cd /d "%USERPROFILE%\Documents\GitHub\Tervina-Care-App"
if errorlevel 1 (echo Project folder not found & pause & exit /b 1)
git pull
cd app
call flutter pub get
call flutter build apk --release --dart-define=API_MODE=real
if errorlevel 1 (echo BUILD FAILED & pause & exit /b 1)
explorer "%CD%\build\app\outputs\flutter-apk"
echo Done
pause
