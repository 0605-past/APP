$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-batch4-diagnose.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('---FIRST 40 PARAS---')
$n = 0
foreach ($p in $doc.Paragraphs) {
  $n++
  if ($n -gt 40) { break }
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  $imgs = $p.Range.InlineShapes.Count
  [void]$sb.AppendLine(("{0}`t{1}`timg={2}`t{3}" -f $n, $p.Style.NameLocal, $imgs, $t.Substring(0, [Math]::Min(80, $t.Length))))
}
[void]$sb.AppendLine('---REF HEADING AREA---')
$hit = $false
$k = 0
foreach ($p in $doc.Paragraphs) {
  $k++
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -match '參考文獻|七、結論|7\.3') { $hit = $true }
  if ($hit) {
    $imgs = $p.Range.InlineShapes.Count
    [void]$sb.AppendLine(("{0}`t{1}`timg={2}`t{3}" -f $k, $p.Style.NameLocal, $imgs, $t.Substring(0, [Math]::Min(100, $t.Length))))
    if ($t -match '^\[3\]') { break }
  }
}
[void]$sb.AppendLine('---PHRASE CONTEXT---')
$needles = @('文字去重','準確率','后','F1','近似重複','0.55','內部','STT 重建','////')
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  foreach ($nd in $needles) {
    if ($t.Contains($nd)) {
      [void]$sb.AppendLine(("[{0}] {1}" -f $nd, $t.Substring(0, [Math]::Min(180, $t.Length))))
      break
    }
  }
}
[void]$sb.AppendLine('---BODY FONT CHECK---')
$checked = 0
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($p.Style.NameLocal -eq '內文' -or $p.Style.NameLocal -eq '內文 (Web)') {
    if ($t.Length -gt 20) {
      $f = $p.Range.Font
      [void]$sb.AppendLine(("FE={0} EN={1} SIZE={2} LS={3} {4}" -f $f.NameFarEast, $f.Name, $f.Size, $p.Format.LineSpacing, $t.Substring(0, [Math]::Min(40, $t.Length))))
      $checked++
      if ($checked -ge 12) { break }
    }
  }
}
[void]$sb.AppendLine('---TABLE5 CELL STYLE---')
$tb = $doc.Tables.Item(5)
$cell = $tb.Cell(1,1)
[void]$sb.AppendLine(("style={0} size={1} text={2}" -f $cell.Range.Paragraphs.Item(1).Style.NameLocal, $cell.Range.Font.Size, ($cell.Range.Text -replace "[\r\a]",'')))
[void]$sb.AppendLine(("tableWidth={0}" -f $tb.PreferredWidth))
try { [void]$sb.AppendLine(("autofit={0}" -f $tb.AllowAutoFit)) } catch {}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
