@echo off
echo Cleaning stale OneDrive build files...
call flutter clean
echo Fetching dependencies...
call flutter pub get
echo Compiling Signed Release APK...
call flutter build apk --release
if %ERRORLEVEL% EQU 0 (
    echo.
    echo ===================================================
    echo SUCCESS! Your signed APK is ready at:
    echo %~dp0build\app\outputs\flutter-apk\app-release.apk
    echo ===================================================
) else (
    echo.
    echo Build failed. Please check output above.
)
pause
