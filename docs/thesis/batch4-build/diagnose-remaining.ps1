$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-remaining.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('---IMAGES PAGES---')
$i = 0
foreach ($s in $doc.InlineShapes) {
  $i++
  $page = $s.Range.Information(3)
  $style = $s.Range.Paragraphs.Item(1).Style.NameLocal
  $txt = ($s.Range.Paragraphs.Item(1).Range.Text -replace "[\r\a]", '').Trim()
  [void]$sb.AppendLine(("IMG{0} PAGE={1} STYLE={2} W={3:N1} TXT={4}" -f $i, $page, $style, $s.Width, $txt))
}
[void]$sb.AppendLine('---SLASH CAPTIONS---')
$pi = 0
foreach ($p in $doc.Paragraphs) {
  $pi++
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '/' -or $p.Style.NameLocal -eq '圖標題' -and $t.Length -le 2) {
    [void]$sb.AppendLine(("P{0} PAGE={1} STYLE={2} TEXT={3}" -f $pi, $p.Range.Information(3), $p.Style.NameLocal, $t))
  }
}
[void]$sb.AppendLine('---WEB BODY---')
$pi = 0
foreach ($p in $doc.Paragraphs) {
  $pi++
  if ($p.Style.NameLocal -eq '內文 (Web)') {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t.Length -gt 80) { $t = $t.Substring(0,80) }
    [void]$sb.AppendLine(("P{0} PAGE={1} SIZE={2} {3}" -f $pi, $p.Range.Information(3), $p.Range.Font.Size, $t))
  }
}
[void]$sb.AppendLine('---LIST PARAS---')
$pi = 0
foreach ($p in $doc.Paragraphs) {
  $pi++
  if ($p.Style.NameLocal -eq '清單段落') {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t.Length -gt 60) { $t = $t.Substring(0,60) }
    [void]$sb.AppendLine(("P{0} PAGE={1} LS={2} {3}" -f $pi, $p.Range.Information(3), $p.Format.LineSpacing, $t))
  }
}
[void]$sb.AppendLine('---FLAG CONTEXTS---')
foreach ($n in @('文字去重','準確率','信','內部','七、結論')) {
  $rng = $doc.Content
  $find = $rng.Find
  $find.ClearFormatting() | Out-Null
  $find.Text = $n
  $find.Forward = $true
  $find.Wrap = 0
  $guard = 0
  while ($find.Execute() -and $guard -lt 12) {
    $guard++
    $para = ($rng.Paragraphs.Item(1).Range.Text -replace "[\r\a]", '').Trim()
    if ($para.Length -gt 140) { $para = $para.Substring(0,140) }
    [void]$sb.AppendLine(("HIT {0} PAGE={1} {2}" -f $n, $rng.Information(3), $para))
    $rng.Collapse(0) | Out-Null
  }
}
[void]$sb.AppendLine('---ENGLISH FONT SAMPLE---')
$checked = 0
$bad = 0
foreach ($p in $doc.Paragraphs) {
  if ($p.Style.NameLocal -ne '內文') { continue }
  $t = $p.Range.Text
  if ($t -notmatch '[A-Za-z]') { continue }
  $checked++
  $name = $p.Range.Font.Name
  if ($name -ne 'Times New Roman' -and $name -ne '') {
    $bad++
    if ($bad -le 15) {
      $short = ($t -replace "[\r\a]", '').Trim()
      if ($short.Length -gt 70) { $short = $short.Substring(0,70) }
      [void]$sb.AppendLine(("ENFONT {0} PAGE={1} {2}" -f $name, $p.Range.Information(3), $short))
    }
  }
  if ($checked -ge 80) { break }
}
[void]$sb.AppendLine("ENCHECKED=$checked BAD=$bad")
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
