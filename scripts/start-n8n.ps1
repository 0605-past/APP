# Intellect Archive - start n8n (loads config/local.env reliably)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $root

$env:IA_PROJECT_ROOT = $root
# Bind IPv4 so http://127.0.0.1:5678 and localhost both work
$env:N8N_HOST = '127.0.0.1'
$env:N8N_PORT = '5678'
$env:N8N_PROTOCOL = 'http'
$env:N8N_EDITOR_BASE_URL = 'http://127.0.0.1:5678/'
$env:N8N_WEBHOOK_URL = 'http://127.0.0.1:5678/'
$env:GENERIC_TIMEZONE = 'Asia/Taipei'
$env:TZ = 'Asia/Taipei'
# n8n 2.39.6 的 REST CORS 會回寫請求 Origin；Webhook 實際限制看節點 allowedOrigins。
$env:N8N_CORS_ORIGIN = 'http://127.0.0.1:8080,http://localhost:8080'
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

function Resolve-N8nLauncher {
    # Prefer .cmd to avoid PowerShell ExecutionPolicy blocking n8n.ps1
    $cmd = Get-Command n8n.cmd -ErrorAction SilentlyContinue
    if ($cmd) {
        return @{ Mode = 'global'; Path = $cmd.Source }
    }
    $npm = Get-Command npm.cmd -ErrorAction SilentlyContinue
    if ($npm) {
        $candidate = Join-Path (Split-Path $npm.Source -Parent) 'n8n.cmd'
        if (Test-Path $candidate) {
            return @{ Mode = 'global'; Path = $candidate }
        }
    }
    return @{ Mode = 'npx'; Path = $null }
}

$envFile = Join-Path $root 'config\local.env'
Import-LocalEnvFile -Path $envFile
$n8n = Resolve-N8nLauncher

Write-Host ''
Write-Host '========================================'
Write-Host '  Intellect Archive - n8n'
Write-Host '========================================'
Write-Host ''
Write-Host "Project: $root"
if (-not $env:GEMINI_API_KEY) {
    Write-Host '[WARN] GEMINI_API_KEY is not set.'
    Write-Host "       Edit config\local.env and add your API key."
    Write-Host '       AI workflows may fail; chapter read/write still works.'
} else {
    $masked = $env:GEMINI_API_KEY.Substring(0, [Math]::Min(8, $env:GEMINI_API_KEY.Length)) + '...'
    Write-Host "[OK] GEMINI_API_KEY loaded ($masked)"
}

if ($n8n.Mode -eq 'global') {
    Write-Host "[OK] Using installed n8n (fast start)"
    Write-Host "     $($n8n.Path)"
} else {
    Write-Host '[INFO] Using npx (slower: downloads/checks packages each time)'
    Write-Host '       One-time fix for faster starts:'
    Write-Host '       npm.cmd install -g n8n'
}

Write-Host ''
Write-Host 'Starting n8n...'
Write-Host 'Browser: http://127.0.0.1:5678'
Write-Host 'If you see "Cannot GET /", wait 20-30s then press F5.'
Write-Host 'DO NOT close this window'
Write-Host '========================================'
Write-Host ''

# Open browser after UI has more time to load (newer n8n is slow)
Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', 'timeout /t 15 /nobreak >nul && start http://127.0.0.1:5678' -WindowStyle Hidden

if ($n8n.Mode -eq 'global') {
    & $n8n.Path
} else {
    # Pin a known-good line if global install is missing
    & npx.cmd --yes n8n@2.31.5
}
