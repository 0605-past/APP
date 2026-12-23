$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

$heading = $null
$caption = $null
foreach ($p in @($doc.Paragraphs)) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  $style = [string]$p.Style.NameLocal
  if ($t -eq '5.3 開發及實驗環境' -and $style -like '*標題*') { $heading = $p }
  if ($t -eq '表5-2 開發及實驗環境' -and $style -like '*表*') { $caption = $p }
}
if (-not $heading -or -not $caption) { throw 'heading or caption missing' }

$prev = $caption.Previous()
$prevText = ($prev.Range.Text -replace "[\r\a]", '')
if ($prevText.Contains([char]12) -or $prev.Range.Text.Contains([char]12)) {
  $prev.Range.Delete() | Out-Null
}

$rng = $heading.Range
$rng.Collapse(1) | Out-Null
$rng.InsertBreak(7) | Out-Null
$heading.Format.KeepWithNext = $true
$caption.Format.KeepWithNext = $true

foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "PAGES=$pages"
