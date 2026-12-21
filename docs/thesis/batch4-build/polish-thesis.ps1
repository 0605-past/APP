$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

# Remove chart images that landed in the figure list.
for ($i = $doc.InlineShapes.Count; $i -ge 1; $i--) {
  $s = $doc.InlineShapes.Item($i)
  $page = $s.Range.Information(3)
  if ($page -le 7 -and [Math]::Abs($s.Width - 419.6) -lt 2) { $s.Delete() }
}

# Heading 3 to school heading size.
foreach ($p in $doc.Paragraphs) {
  if ($p.Style.NameLocal -eq '標題 3') {
    $p.Range.Font.NameFarEast = '標楷體'
    $p.Range.Font.Name = 'Times New Roman'
    $p.Range.Font.Size = 16
    $p.Format.LineSpacingRule = 4
    $p.Format.LineSpacing = 24
  }
}

# Gantt table: keep the first column readable.
$gantt = $doc.Tables.Item(5)
$gantt.AllowAutoFit = $false
$gantt.AutoFitBehavior(0) | Out-Null
$usable = 453.5
$gantt.Columns.Item(1).Width = 148
for ($c = 2; $c -le 11; $c++) { $gantt.Columns.Item($c).Width = 30.5 }
$gantt.Range.Font.Size = 9
$gantt.Range.Font.NameFarEast = '標楷體'
$gantt.Range.Font.Name = 'Times New Roman'
$gantt.Range.ParagraphFormat.Alignment = 1
$gantt.Columns.Item(1).Cells | ForEach-Object { $_.Range.ParagraphFormat.Alignment = 0 }
$gantt.Rows.Item(1).HeadingFormat = -1
$gantt.Rows.Item(1).Range.Font.Bold = 1

for ($ti = 6; $ti -le $doc.Tables.Count; $ti++) {
  $tb = $doc.Tables.Item($ti)
  $tb.Rows.Item(1).HeadingFormat = -1
  $tb.Rows.AllowBreakAcrossPages = 0
}

# Widen the Chrome flowchart so branch labels stay readable.
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '圖4-10 瀏覽器語音辨識備援的提交與事件寫入流程圖') {
    $prev = $p.Previous()
    if ($prev -and $prev.Range.InlineShapes.Count -gt 0) {
      $pic = $prev.Range.InlineShapes.Item(1)
      $pic.LockAspectRatio = -1
      $pic.Width = 16.0 * 28.35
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
Write-Output "PAGES=$pages"
