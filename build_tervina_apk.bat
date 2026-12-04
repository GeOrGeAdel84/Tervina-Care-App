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

rem Name the build GA_Tervina_v<N>.apk next to app-release.apk. The counter is the last
rem number used, kept in %USERPROFILE%\tervina_apk_version.txt (created on first run,
rem starts at 3 by hand, so the first scripted build is v4).
set "VER_FILE=%USERPROFILE%\tervina_apk_version.txt"
set "VER=3"
if exist "%VER_FILE%" set /p VER=<"%VER_FILE%"
set /a VER+=1 >nul
set "OUT_DIR=%CD%\build\app\outputs\flutter-apk"
set "OUT_NAME=GA_Tervina_v%VER%.apk"
copy /Y "%OUT_DIR%\app-release.apk" "%OUT_DIR%\%OUT_NAME%" >nul
if errorlevel 1 (echo COPY FAILED - the APK is still there as app-release.apk & pause & exit /b 1)
>"%VER_FILE%" echo %VER%
echo Built %OUT_NAME%
explorer "%OUT_DIR%"
echo Done
pause
