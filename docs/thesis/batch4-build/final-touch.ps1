$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$SrcPng = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow.png'
$CropPng = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow-crop.png'
$DocPath = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'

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
$pad = 16
$minX = [Math]::Max(0, $minX - $pad)
$minY = [Math]::Max(0, $minY - $pad)
$maxX = [Math]::Min($bmp.Width - 1, $maxX + $pad)
$maxY = [Math]::Min($bmp.Height - 1, $maxY + $pad)
$w = $maxX - $minX + 1
$h = $maxY - $minY + 1
$crop = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($crop)
$g.DrawImage($bmp, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), (New-Object System.Drawing.Rectangle $minX, $minY, $w, $h), [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()
$bmp.Dispose()
$crop.Save($CropPng, [System.Drawing.Imaging.ImageFormat]::Png)
$crop.Dispose()

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($DocPath)

$dup = '這次測試沒有呼叫 Chrome 的完整提交方法。'
$seen = 0
foreach ($p in @($doc.Paragraphs)) {
  $t = $p.Range.Text
  if ($t.Contains($dup)) {
    $seen++
    if ($seen -eq 2) {
      $rng = $p.Range
      $find = $rng.Find
      $find.ClearFormatting() | Out-Null
      $find.Text = $dup
      $find.Replacement.Text = ''
      $find.Forward = $true
      $find.Wrap = 0
      [void]$find.Execute($dup, $false, $false, $false, $false, $false, $true, 0, $false, '', 2)
    }
  }
}

$replaced = $false
foreach ($s in @($doc.InlineShapes)) {
  $para = $s.Range.Paragraphs.Item(1)
  $next = $para.Next()
  $cap = ''
  if ($next) { $cap = ($next.Range.Text -replace "[\r\a]", '').Trim() }
  if ($cap -like '圖 4-21*' -or $cap -like '圖4-21*') {
    $width = $s.Width
    $range = $s.Range
    $s.Delete() | Out-Null
    $newShape = $range.InlineShapes.AddPicture($CropPng, $false, $true)
    $newShape.LockAspectRatio = $true
    $newShape.Width = [Math]::Max($width, 430)
    $replaced = $true
    break
  }
}

foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "DUPSEEN=$seen REPLACED=$replaced PAGES=$pages CROP=${w}x${h}"
