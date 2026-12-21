$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

$targets = @(
  '表3-2 資料表與存取條件',
  '表3-3 n8n AI 工作流一覽',
  '表5-2 開發及實驗環境'
)
$done = 0
foreach ($p in @($doc.Paragraphs)) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($targets -contains $t) {
    $rng = $p.Range
    $rng.Collapse(1) | Out-Null
    $rng.InsertBreak(7) | Out-Null
    $p.Format.KeepWithNext = $true
    $done++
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
Write-Output "BREAKS=$done PAGES=$pages"
