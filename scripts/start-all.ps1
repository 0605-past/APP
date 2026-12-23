# 一次開啟專題：n8n、語音伺服器（Whisper + 老師聲紋）、Flutter 筆記 App
# 已經在跑的服務會沿用，不會重複啟動。
$ErrorActionPreference = 'Stop'
$scripts = $PSScriptRoot

function Test-Port([int]$Port) {
  return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}

function Start-ServiceWindow([string]$Title, [string]$Script) {
  Write-Host "啟動 $Title ..." -ForegroundColor Cyan
  Start-Process powershell -ArgumentList @(
    '-NoExit',
    '-ExecutionPolicy', 'Bypass',
    '-File', (Join-Path $scripts $Script)
  ) -WorkingDirectory (Split-Path -Parent $scripts)
}

function Wait-Ready([string]$Name, [scriptblock]$Probe, [int]$Seconds) {
  $deadline = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $deadline) {
    try {
      if (& $Probe) {
        Write-Host "$Name 已就緒" -ForegroundColor Green
        return $true
      }
    } catch { }
    Start-Sleep -Seconds 2
  }
  Write-Host "$Name 在 $Seconds 秒內沒有就緒，請看它的視窗裡的錯誤" -ForegroundColor Yellow
  return $false
}

Write-Host ''
Write-Host '========================================'
Write-Host '  智慧課堂筆記  一次啟動'
Write-Host '========================================'
Write-Host ''

if (Test-Port 5678) {
  Write-Host 'n8n 已在執行（port 5678），沿用' -ForegroundColor Green
} else {
  Start-ServiceWindow 'n8n' 'start-n8n.ps1'
}

if (Test-Port 8765) {
  Write-Host '語音伺服器已在執行（port 8765），沿用' -ForegroundColor Green
} else {
  Start-ServiceWindow '語音伺服器' 'run-speech-server.ps1'
}

$n8nOk = Wait-Ready 'n8n' {
  (Invoke-WebRequest 'http://127.0.0.1:5678/healthz' -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200
} 90

$speechOk = Wait-Ready '語音伺服器（Whisper 載入中）' {
  $h = Invoke-RestMethod 'http://127.0.0.1:8765/health' -TimeoutSec 3
  return ($h.ok -eq $true -and $h.asr -eq $true)
} 180

if (-not $n8nOk) {
  Write-Host 'AI 功能（摘要、問答）可能無法使用。' -ForegroundColor Yellow
}
if (-not $speechOk) {
  Write-Host 'Whisper 尚未就緒，App 會暫時改用 Chrome 辨識。' -ForegroundColor Yellow
}

Write-Host ''
Write-Host '接著啟動筆記 App。請不要關閉 n8n 與語音伺服器的視窗。' -ForegroundColor Cyan
Write-Host ''
& (Join-Path $scripts 'run-app.ps1')
