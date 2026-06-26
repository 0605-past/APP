# 啟動 Flutter Web（Chrome）
$FlutterRoot = "C:\src\flutter"
$env:Path = "$FlutterRoot\bin;" + [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

$apiBase = $env:API_BASE_URL
if (-not $apiBase) {
  $configFile = Join-Path $ProjectRoot "config\local.env"
  if (Test-Path $configFile) {
    Get-Content $configFile | ForEach-Object {
      if ($_ -match '^\s*N8N_BASE_URL\s*=\s*(.+)\s*$') { $apiBase = $matches[1].Trim() }
    }
  }
}
if (-not $apiBase) { $apiBase = "http://localhost:5678" }

Write-Host "API_BASE_URL = $apiBase" -ForegroundColor Cyan
flutter run -d chrome --dart-define=API_BASE_URL=$apiBase
