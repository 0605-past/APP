# Intellect Archive - start n8n (loads config/local.env reliably)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $root

$env:IA_PROJECT_ROOT = $root
$env:N8N_HOST = 'localhost'
$env:N8N_PORT = '5678'
$env:N8N_PROTOCOL = 'http'
$env:WEBHOOK_URL = 'http://localhost:5678/'
$env:GENERIC_TIMEZONE = 'Asia/Taipei'
$env:TZ = 'Asia/Taipei'
$env:N8N_CORS_ORIGIN = '*'
$env:N8N_BLOCK_ENV_ACCESS_IN_NODE = 'false'
$env:N8N_BLOCK_ENV_ACCESS_IN_EXPRESSIONS = 'false'
$env:NODE_FUNCTION_ALLOW_BUILTIN = 'fs'

function Import-LocalEnvFile {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return }
    $raw = Get-Content -Path $Path -Raw -Encoding UTF8
    if ($raw.Length -gt 0 -and [int][char]$raw[0] -eq 0xFEFF) {
        $raw = $raw.Substring(1)
    }
    foreach ($line in ($raw -split "`r?`n")) {
        $line = $line.Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }
        $idx = $line.IndexOf('=')
        if ($idx -lt 1) { continue }
        $key = $line.Substring(0, $idx).Trim()
        $val = $line.Substring($idx + 1).Trim().Trim('"').Trim("'")
        if ($key -and $val) {
            Set-Item -Path "env:$key" -Value $val
        }
    }
}

$envFile = Join-Path $root 'config\local.env'
Import-LocalEnvFile -Path $envFile

Write-Host ''
Write-Host '========================================'
Write-Host '  Intellect Archive - n8n'
Write-Host '========================================'
Write-Host ''
Write-Host "Project: $root"
if (-not $env:GEMINI_API_KEY) {
    Write-Host '[WARN] GEMINI_API_KEY is not set.'
    Write-Host "       Expected file: $envFile"
    Write-Host '       Add: GEMINI_API_KEY=your-key-here'
} else {
    $masked = $env:GEMINI_API_KEY.Substring(0, [Math]::Min(8, $env:GEMINI_API_KEY.Length)) + '...'
    Write-Host "[OK] GEMINI_API_KEY loaded ($masked)"
}
Write-Host ''
Write-Host 'Starting n8n...'
Write-Host 'Browser: http://localhost:5678'
Write-Host 'DO NOT close this window'
Write-Host '========================================'
Write-Host ''

Start-Job { Start-Sleep 6; Start-Process 'http://localhost:5678' } | Out-Null
npx --yes n8n
