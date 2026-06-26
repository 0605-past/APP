# Intellect Archive — 重灌後還原腳本
# 以系統管理員身分執行較穩定：右鍵 PowerShell → 以系統管理員身分執行

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot

Write-Host "=== Intellect Archive 環境還原 ===" -ForegroundColor Cyan

# 1. Git（若尚未安裝）
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host "安裝 Git..."
  winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
}

# 2. Node.js（n8n 本機用）
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  Write-Host "安裝 Node.js LTS..."
  winget install --id OpenJS.NodeJS.LTS -e --accept-source-agreements --accept-package-agreements
}

# 3. Flutter SDK
$FlutterRoot = "C:\src\flutter"
if (-not (Test-Path "$FlutterRoot\bin\flutter.bat")) {
  Write-Host "下載 Flutter stable..."
  New-Item -ItemType Directory -Path C:\src -Force | Out-Null
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 $FlutterRoot
}

$env:Path = "$FlutterRoot\bin;" + [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# 4. 將 Flutter 永久加入使用者 PATH
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$FlutterRoot\bin*") {
  [Environment]::SetEnvironmentVariable("Path", "$userPath;$FlutterRoot\bin", "User")
  Write-Host "已將 Flutter 加入使用者 PATH"
}

# 5. Flutter 依賴
Set-Location $ProjectRoot
flutter pub get

# 6. 本機設定檔
$configExample = Join-Path $ProjectRoot "config\local.env.example"
$configLocal = Join-Path $ProjectRoot "config\local.env"
if (-not (Test-Path $configLocal) -and (Test-Path $configExample)) {
  Copy-Item $configExample $configLocal
  Write-Host "已建立 config\local.env（請填入 API Key 與 Sheets ID）"
}

Write-Host ""
Write-Host "=== 完成 ===" -ForegroundColor Green
Write-Host "1. 開啟「開發人員模式」：start ms-settings:developers （Flutter 外掛需要）"
Write-Host "2. 設定 n8n：見 n8n\README.md"
Write-Host "3. 啟動 n8n：  .\scripts\start-n8n.ps1"
Write-Host "4. 啟動 App：   .\scripts\run-app.ps1"
flutter doctor
