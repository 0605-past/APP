$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

function Move-CaptionToNextPage([string]$caption) {
  foreach ($p in $doc.Paragraphs) {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t -eq $caption) {
      $p.Range.InsertBreak(7) | Out-Null
      return
    }
  }
}
Move-CaptionToNextPage '表5-2 開發及實驗環境'
Move-CaptionToNextPage '表6-2 成對文字重複與修正分類'

$pair = $null
foreach ($tb in $doc.Tables) {
  $first = ($tb.Cell(1,1).Range.Text -replace "[\r\a]", '').Trim()
  if ($first -eq '方法') { $pair = $tb }
}
if ($pair) {
  $pair.AllowAutoFit = $false
  $pair.Columns.Item(1).Width = 168
  $pair.Columns.Item(2).Width = 70
  $pair.Columns.Item(3).Width = 70
  $pair.Columns.Item(4).Width = 62
  $pair.Columns.Item(5).Width = 78
  $pair.Range.Font.Size = 12
}

foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "PAGES=$pages"
