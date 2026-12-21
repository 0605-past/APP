$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

$restored = 0
$paras = @($doc.Paragraphs)
for ($i = 0; $i -lt $paras.Count; $i++) {
  $p = $paras[$i]
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($p.Style.NameLocal -eq '表標題' -and $t -eq '') {
    $next = ''
    if ($i + 1 -lt $paras.Count) { $next = ($paras[$i+1].Range.Text -replace "[\r\a]", '').Trim() }
    $caption = $null
    if ($next -eq '項目') { $caption = '表5-2 開發及實驗環境' }
    if ($next -eq '方法') { $caption = '表6-2 成對文字重複與修正分類' }
    if ($caption) {
      $rng = $p.Range
      $rng.MoveEnd(1, -1) | Out-Null
      $rng.Text = $caption
      $p.Style = '表標題'
      $p.Range.Font.NameFarEast = '標楷體'
      $p.Range.Font.Name = 'Times New Roman'
      $p.Range.Font.Size = 12
      $p.Range.Font.Bold = $true
      $p.Alignment = 1
      $restored++
    }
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
Write-Output "RESTORED=$restored PAGES=$pages"
