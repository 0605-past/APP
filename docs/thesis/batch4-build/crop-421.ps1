$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$SrcPng = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow-v2.png'
$OutPng = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow.png'
$bmp = [System.Drawing.Bitmap]::FromFile($SrcPng)
$minX = $bmp.Width; $minY = $bmp.Height; $maxX = 0; $maxY = 0
for ($y = 0; $y -lt $bmp.Height; $y++) {
  for ($x = 0; $x -lt $bmp.Width; $x++) {
    $c = $bmp.GetPixel($x, $y)
    if ($c.R -lt 250 -or $c.G -lt 250 -or $c.B -lt 250) {
      if ($x -lt $minX) { $minX = $x }
      if ($y -lt $minY) { $minY = $y }
      if ($x -gt $maxX) { $maxX = $x }
      if ($y -gt $maxY) { $maxY = $y }
    }
  }
}
$pad = 18
$minX = [Math]::Max(0, $minX - $pad)
$minY = [Math]::Max(0, $minY - $pad)
$maxX = [Math]::Min($bmp.Width - 1, $maxX + $pad)
$maxY = [Math]::Min($bmp.Height - 1, $maxY + $pad)
$w = $maxX - $minX + 1
$h = $maxY - $minY + 1
$crop = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($crop)
$g.DrawImage($bmp, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), (New-Object System.Drawing.Rectangle $minX, $minY, $w, $h), [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $bmp.Dispose()
$crop.Save($OutPng, [System.Drawing.Imaging.ImageFormat]::Png)
$crop.Dispose()
Write-Output "CROP=${w}x${h}"
