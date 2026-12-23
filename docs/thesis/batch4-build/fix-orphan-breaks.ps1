$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

# Remove page-break-only paragraphs that were inserted before the two table captions.
$toDelete = @()
foreach ($p in $doc.Paragraphs) {
  $raw = $p.Range.Text
  if ($raw -eq ([char]12 + "`r") -or $raw -eq ([string][char]12 + [string][char]13)) {
    $toDelete += $p
  }
}
foreach ($p in $toDelete) { $p.Range.Delete() | Out-Null }

foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '5.3 開發及實驗環境' -or $t -eq '表5-2 開發及實驗環境' -or $t -eq '6.4.1 歷史成對文字分類' -or $t -eq '表6-2 成對文字重複與修正分類') {
    $p.Format.KeepWithNext = $true
    $p.Format.KeepTogether = $true
  }
}
foreach ($tb in $doc.Tables) {
  $first = ($tb.Cell(1,1).Range.Text -replace "[\r\a]", '').Trim()
  if ($first -eq '項目' -or $first -eq '方法') {
    $tb.Rows.AllowBreakAcrossPages = $false
    foreach ($row in $tb.Rows) { $row.Range.ParagraphFormat.KeepTogether = $true }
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
Write-Output "DELETED=$($toDelete.Count) PAGES=$pages"
