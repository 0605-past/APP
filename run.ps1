# Intellect Archive - run in Chrome (works even if flutter is not on PATH)
$env:Path = "C:\src\flutter\bin;" + $env:Path
Set-Location $PSScriptRoot
& "C:\src\flutter\bin\flutter.bat" run -d chrome --dart-define=API_BASE_URL=http://localhost:5678
