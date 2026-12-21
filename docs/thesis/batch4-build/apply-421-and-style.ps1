$ErrorActionPreference = 'Stop'
$Png = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow.png'
$DocPath = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($DocPath)

$fixed = 0
foreach ($p in @($doc.Paragraphs)) {
  if ([string]$p.Style.NameLocal -eq '內文 (Web)') {
    $p.Style = '內文'
    $p.Range.Font.NameFarEast = '標楷體'
    $p.Range.Font.Name = 'Times New Roman'
    $p.Range.Font.Size = 14
    $p.Range.Font.Bold = 0
    $p.Format.LineSpacingRule = 4
    $p.Format.LineSpacing = 24
    $fixed++
  }
}

$replaced = $false
foreach ($s in @($doc.InlineShapes)) {
  $para = $s.Range.Paragraphs.Item(1)
  $next = $para.Next()
  $cap = ''
  if ($next) { $cap = ($next.Range.Text -replace "[\r\a]", '').Trim() }
  if ($cap -like '圖 4-21*' -or $cap -like '圖4-21*') {
    $range = $s.Range
    $s.Delete() | Out-Null
    $newShape = $range.InlineShapes.AddPicture($Png, $false, $true)
    $newShape.LockAspectRatio = $true
    $newShape.Width = 450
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
Write-Output "FIXED=$fixed REPLACED=$replaced PAGES=$pages"
