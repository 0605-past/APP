$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-formula-crop.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$eq = $doc.OMaths.Item(3)
[void]$sb.AppendLine('EQ3 LINEAR:')
[void]$sb.AppendLine($eq.Range.Text)
try { [void]$sb.AppendLine($eq.Range.WordOpenXML) } catch { [void]$sb.AppendLine('NO XML') }
[void]$sb.AppendLine('---IMAGE CROPS---')
$i = 0
foreach ($s in $doc.InlineShapes) {
  $i++
  $cap = ''
  $next = $s.Range.Paragraphs.Item(1).Next()
  if ($next) { $cap = ($next.Range.Text -replace "[\r\a]", '').Trim() }
  $crop = ''
  try {
    $pf = $s.PictureFormat
    $crop = ("crop L={0:N1} R={1:N1} T={2:N1} B={3:N1}" -f $pf.CropLeft, $pf.CropRight, $pf.CropTop, $pf.CropBottom)
  } catch { $crop = 'nocrop' }
  [void]$sb.AppendLine(("IMG{0} W={1:N1} H={2:N1} {3} CAP={4}" -f $i, $s.Width, $s.Height, $crop, $cap))
}
$full = $doc.Content.Text
foreach ($n in @('Bu','AISHELL','Desplanques','ECAPA','NotebookLM','OneNote')) {
  [void]$sb.AppendLine(("HIT {0}={1}" -f $n, ([regex]::Matches($full, [regex]::Escape($n))).Count))
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
