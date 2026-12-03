@echo off
setlocal enabledelayedexpansion
cd /d "%USERPROFILE%\Documents\GitHub\Tervina-Care-App"
if errorlevel 1 (echo Project folder not found & pause & exit /b 1)
if not exist "%USERPROFILE%\tervina_api_url.txt" (echo Missing file %USERPROFILE%\tervina_api_url.txt with the server address & pause & exit /b 1)
set /p API_URL=<"%USERPROFILE%\tervina_api_url.txt"

rem Optional push notifications. Create %USERPROFILE%\tervina_push.txt with 4 lines:
rem   1  Firebase API key      (apiKey)
rem   2  Firebase App ID       (starts with 1:)
rem   3  Firebase Sender ID    (project number)
rem   4  Firebase Project ID
rem Leave the file out and the app builds exactly as before, push off.
set "PUSH_ARGS="
if exist "%USERPROFILE%\tervina_push.txt" (
  set /a N=0
  for /f "usebackq delims=" %%L in ("%USERPROFILE%\tervina_push.txt") do (
    set /a N+=1
    set "V!N!=%%L"
  )
  if defined V4 (
    set "PUSH_ARGS=--dart-define=PUSH_ENABLED=true --dart-define=FIREBASE_API_KEY=!V1! --dart-define=FIREBASE_APP_ID=!V2! --dart-define=FIREBASE_SENDER_ID=!V3! --dart-define=FIREBASE_PROJECT_ID=!V4!"
  ) else (
    echo Push values file found but incomplete - building without push.
  )
)

git pull
cd app
call flutter pub get
call flutter build apk --release --dart-define=API_MODE=real --dart-define=API_BASE_URL=%API_URL% !PUSH_ARGS!
if errorlevel 1 (echo BUILD FAILED & pause & exit /b 1)
explorer "%CD%\build\app\outputs\flutter-apk"
echo Done
pause
