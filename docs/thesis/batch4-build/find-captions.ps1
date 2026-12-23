$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-caption-find.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$i = 0
foreach ($p in $doc.Paragraphs) {
  $i++
  $t = ($p.Range.Text -replace "[\r\a]", '')
  if ($t -match '表5-2|表6-2|開發及實驗環境|成對文字重複') {
    $page = $p.Range.Information(3)
    [void]$sb.AppendLine(("P{0} page={1} style={2} text=[{3}]" -f $i, $page, $p.Style.NameLocal, $t.Trim()))
  }
}
[void]$sb.AppendLine('---NEAR 5.3---')
$i = 0
$hit = $false
foreach ($p in $doc.Paragraphs) {
  $i++
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '5.3 開發及實驗環境') { $hit = $true; $n = 0 }
  if ($hit) {
    $page = $p.Range.Information(3)
    $codes = ($p.Range.Text.ToCharArray() | ForEach-Object { [int]$_ }) -join ','
    [void]$sb.AppendLine(("P{0} page={1} style={2} text=[{3}] codes={4}" -f $i, $page, $p.Style.NameLocal, $t, $codes))
    $n++
    if ($n -ge 8) { break }
  }
}
[void]$sb.AppendLine('---NEAR 6.4.1---')
$i = 0
$hit = $false
foreach ($p in $doc.Paragraphs) {
  $i++
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '6.4.1 歷史成對文字分類') { $hit = $true; $n = 0 }
  if ($hit) {
    $page = $p.Range.Information(3)
    [void]$sb.AppendLine(("P{0} page={1} style={2} text=[{3}]" -f $i, $page, $p.Style.NameLocal, $t))
    $n++
    if ($n -ge 10) { break }
  }
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
