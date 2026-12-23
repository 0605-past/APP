@echo off
setlocal
set "PATH=C:\src\flutter\bin;%PATH%"
cd /d C:\intellect_archive_app
flutter run -d chrome --web-port=8080 --dart-define=API_BASE_URL=http://localhost:5678
endlocal
