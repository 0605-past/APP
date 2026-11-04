# 匯入 v_3 建議的 n8n 工作流（避免舊版章節讀寫與 app-data-store 衝突）
$ErrorActionPreference = "Stop"
$wfDir = Join-Path $PSScriptRoot "..\n8n\workflows"

# 勿匯入 ia-save-chapter-content / ia-get-chapter-content（與 ia-app-data-store 路徑重複 → 409）
$workflowFiles = @(
  "ia-app-data-store.json",
  "ia-ai-fix.json",
  "ia-chat-with-chapter.json",
  "ia-generate-summary.json",
  "ia-process-image.json",
  "ia-process-link.json",
  "ia-review-quiz.json"
)

Write-Host "匯入 $($workflowFiles.Count) 個工作流（v_3 清單）..." -ForegroundColor Cyan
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
Write-Host "  1. 刪除或 Deactivate 舊的「IA - save-chapter-content」「IA - get-chapter-content」"
Write-Host "  2. Active 上面 7 個 IA - 工作流（含 IA - app-data-store）"
Write-Host "  3. 若仍見 409，重啟 n8n 後再 Active 一次"
