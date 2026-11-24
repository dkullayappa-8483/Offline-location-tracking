Write-Host "Cleaning stale OneDrive build files..." -ForegroundColor Cyan
flutter clean

Write-Host "Fetching dependencies..." -ForegroundColor Cyan
flutter pub get

Write-Host "Compiling Signed Release APK..." -ForegroundColor Green
flutter build apk --release

if ($LASTEXITCODE -eq 0) {
    Write-Host "`nSUCCESS! Your signed APK is ready at:" -ForegroundColor Green
    Write-Host "$PSScriptRoot\build\app\outputs\flutter-apk\app-release.apk`n" -ForegroundColor Yellow
} else {
    Write-Host "`nBuild encountered an issue. See log above." -ForegroundColor Red
}
