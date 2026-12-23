# 啟動「老師聲紋鎖定」本機伺服器（給筆記 App 的錄音過濾功能使用）
# 需要先依 tool\speech_lab 的說明建立 C:\intellect_data\venv 虛擬環境。
$Venv = "C:\intellect_data\venv\Scripts\python.exe"
$Lab = Join-Path (Split-Path -Parent $PSScriptRoot) "tool\speech_lab"

if (-not (Test-Path $Venv)) {
  Write-Host "找不到 $Venv ，請先建立 Python 環境（見 tool\speech_lab）" -ForegroundColor Yellow
  exit 1
}

Set-Location $Lab
$env:PYTHONWARNINGS = "ignore"
# faster-whisper 需要 CUDA 的 cublas；這份 venv 的檔案在 torch\lib
$torchLib = "C:\intellect_data\venv\Lib\site-packages\torch\lib"
if (Test-Path $torchLib) {
  $env:Path = "$torchLib;" + $env:Path
}
Write-Host "老師聲紋伺服器啟動中：http://127.0.0.1:8765 （第一次載入模型約需 10～20 秒）" -ForegroundColor Cyan
& $Venv -m uvicorn teacher_server:app --host 127.0.0.1 --port 8765
