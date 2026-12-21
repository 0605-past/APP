$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Out = 'C:\intellect_archive_app\docs\thesis\batch5-build\figures'
New-Item -ItemType Directory -Force -Path $Out | Out-Null

function Get-ContentBox([System.Drawing.Bitmap]$bmp, [int]$threshold) {
  $minX = $bmp.Width; $minY = $bmp.Height; $maxX = -1; $maxY = -1
  for ($y = 0; $y -lt $bmp.Height; $y += 2) {
    for ($x = 0; $x -lt $bmp.Width; $x += 2) {
      $c = $bmp.GetPixel($x, $y)
      $bright = [Math]::Max($c.R, [Math]::Max($c.G, $c.B))
      if ($bright -ge $threshold) {
        if ($x -lt $minX) { $minX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  if ($maxX -lt 0) { throw 'no content pixels' }
  $pad = 18
  $minX = [Math]::Max(0, $minX - $pad)
  $minY = [Math]::Max(0, $minY - $pad)
  $maxX = [Math]::Min($bmp.Width - 1, $maxX + $pad)
  $maxY = [Math]::Min($bmp.Height - 1, $maxY + $pad)
  return New-Object System.Drawing.Rectangle $minX, $minY, ($maxX - $minX + 1), ($maxY - $minY + 1)
}

function Save-Crop([string]$src, [string]$name, [int]$threshold) {
  $bmp = [System.Drawing.Bitmap]::FromFile($src)
  $rect = Get-ContentBox $bmp $threshold
  $crop = $bmp.Clone($rect, $bmp.PixelFormat)
  $path = Join-Path $Out $name
  $crop.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  '{0} {1}x{2} from {3}x{4}' -f $name, $crop.Width, $crop.Height, $bmp.Width, $bmp.Height
  $crop.Dispose(); $bmp.Dispose()
}

Save-Crop 'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-text-workflow.png' 'fig3-5-n8n-text.png' 48
Save-Crop 'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-process-image.png' 'fig3-6-n8n-ocr.png' 48
Save-Crop 'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-process-link.png' 'fig3-7-n8n-link.png' 48
Copy-Item -LiteralPath 'C:\intellect_archive_app\docs\thesis\figures\shot-summary.png' -Destination (Join-Path $Out 'fig4-12-summary.png') -Force
Copy-Item -LiteralPath 'C:\intellect_archive_app\docs\thesis\figures\shot-review-quiz.png' -Destination (Join-Path $Out 'fig4-13-quiz.png') -Force
'copied summary and full quiz screenshots'
