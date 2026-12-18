@echo off
echo [1/4] Building Web...
call flutter build web --release

echo [2/4] Building Android APK...
call flutter build apk --release

echo [3/4] Building Windows...
call flutter build windows --release

echo [4/4] Organizing files into 'READY_TO_UPLOAD' folder...
if exist READY_TO_UPLOAD rmdir /s /q READY_TO_UPLOAD
mkdir READY_TO_UPLOAD
xcopy /E /I /Y build\web READY_TO_UPLOAD\web
copy /Y build\app\outputs\flutter-apk\app-release.apk READY_TO_UPLOAD\app-release.apk
powershell -Command "Compress-Archive -Path 'build\windows\x64\runner\Release\*' -DestinationPath 'READY_TO_UPLOAD\windows-app.zip' -Force"

echo Done! Opening output folder...
explorer READY_TO_UPLOAD
pause