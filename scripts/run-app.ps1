# Start Flutter Web (Chrome)
$FlutterRoot = "C:\src\flutter"
$env:Path = "$FlutterRoot\bin;" + [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

$apiBase = $env:API_BASE_URL
$supabaseUrl = $env:SUPABASE_URL
$supabaseKey = $env:SUPABASE_ANON_KEY

$configFile = Join-Path $ProjectRoot "config\local.env"
if (Test-Path $configFile) {
  Get-Content $configFile | ForEach-Object {
    if ($_ -match '^\s*N8N_BASE_URL\s*=\s*(.+)\s*$') {
      if (-not $apiBase) { $apiBase = $matches[1].Trim() }
    }
    if ($_ -match '^\s*SUPABASE_URL\s*=\s*(.+)\s*$') {
      if (-not $supabaseUrl) { $supabaseUrl = $matches[1].Trim() }
    }
    if ($_ -match '^\s*SUPABASE_ANON_KEY\s*=\s*(.+)\s*$') {
      if (-not $supabaseKey) { $supabaseKey = $matches[1].Trim() }
    }
  }
}

if (-not $apiBase) {
  $apiBase = "http://localhost:5678"
}

Write-Host ("API_BASE_URL = " + $apiBase) -ForegroundColor Cyan
if ($supabaseUrl) {
  Write-Host ("SUPABASE_URL = " + $supabaseUrl) -ForegroundColor Cyan
} else {
  Write-Host "SUPABASE_URL missing - set config/local.env" -ForegroundColor Yellow
}

$flutterArgs = @(
  "run",
  "-d", "chrome",
  "--web-port=8080",
  ("--dart-define=API_BASE_URL=" + $apiBase)
)

if ($supabaseUrl) {
  $flutterArgs += ("--dart-define=SUPABASE_URL=" + $supabaseUrl)
}
if ($supabaseKey) {
  $flutterArgs += ("--dart-define=SUPABASE_ANON_KEY=" + $supabaseKey)
}

& flutter @flutterArgs
