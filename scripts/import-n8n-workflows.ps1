# 匯入現行七條 AI 工作流。課程與章節走 Supabase，不再匯入 app-data-store。
$ErrorActionPreference = "Stop"
$wfDir = Join-Path $PSScriptRoot "..\n8n\workflows"

$workflowFiles = @(
  "ia-ai-fix.json",
  "ia-chat-with-chapter.json",
  "ia-generate-summary.json",
  "ia-process-image.json",
  "ia-process-link.json",
  "ia-review-quiz.json",
  "ia-suggest-terms.json"
)

Write-Host "匯入 $($workflowFiles.Count) 個工作流（現行 AI 清單）..." -ForegroundColor Cyan
foreach ($name in $workflowFiles) {
  $path = Join-Path $wfDir $name
  if (-not (Test-Path $path)) {
    Write-Host "  [SKIP] 找不到 $name" -ForegroundColor Yellow
    continue
  }
  Write-Host "  -> $name"
  npx --yes n8n import:workflow --input="$path"
}
Write-Host ""
Write-Host "完成。請到 http://localhost:5678 ：" -ForegroundColor Green
Write-Host "  1. 停用已退役的「IA - app-data-store」「IA - save-chapter-content」「IA - get-chapter-content」"
Write-Host "  2. Active 上面 7 個 IA AI 工作流"
Write-Host "  3. 若仍見 409，重啟 n8n 後再 Active 一次"
