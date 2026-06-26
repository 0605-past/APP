# 一鍵匯入全部 n8n 工作流（需先關閉正在跑的 n8n，或另開終端機）
$ErrorActionPreference = "Stop"
$wfDir = Join-Path $PSScriptRoot "..\n8n\workflows"
$files = Get-ChildItem $wfDir -Filter "ia-*.json" | Sort-Object Name

Write-Host "匯入 $($files.Count) 個工作流..." -ForegroundColor Cyan
foreach ($f in $files) {
  Write-Host "  -> $($f.Name)"
  npx --yes n8n import:workflow --input="$($f.FullName)"
}
Write-Host "完成。請到 http://localhost:5678 將每個 IA - 工作流 Active 打開。" -ForegroundColor Green
