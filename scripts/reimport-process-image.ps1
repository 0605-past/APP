# Re-import only the process-image workflow (n8n can stay running)
$ErrorActionPreference = "Stop"
$wf = Join-Path $PSScriptRoot "..\n8n\workflows\ia-process-image.json"
Write-Host "Importing $wf ..." -ForegroundColor Cyan
npx --yes n8n import:workflow --input="$wf"
Write-Host "Done. Open n8n -> IA - process-image -> Active ON" -ForegroundColor Green
