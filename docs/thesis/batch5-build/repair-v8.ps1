$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.pdf'
$Log = 'C:\intellect_archive_app\docs\thesis\batch5-build\repair-v8-log.txt'
$lines = New-Object System.Collections.Generic.List[string]
function Log([string]$m) { $lines.Add($m); Write-Output $m }
function Get-ParaText($p) { return (($p.Range.Text -replace "[\r\a]", '').Trim()) }
function Find-ParaExact($doc, [string]$exact) {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    if ((Get-ParaText $doc.Paragraphs.Item($i)) -eq $exact) { return $doc.Paragraphs.Item($i) }
  }
  return $null
}
function Find-ParaStarts($doc, [string]$prefix) {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    if ((Get-ParaText $doc.Paragraphs.Item($i)).StartsWith($prefix)) { return $doc.Paragraphs.Item($i) }
  }
  return $null
}
function Set-ParaText($p, [string]$text) {
  $r = $p.Range.Duplicate
  $r.MoveEnd(1, -1) | Out-Null
  $r.Text = $text
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $false)
try {
  $h223 = Find-ParaExact $doc '2.2.3 文字相似度與逐字稿去重'
  if ($null -eq $h223) { throw 'missing 2.2.3' }
  Set-ParaText $h223 '2.2.3 文字相似度、暫存判斷與事件寫入'

  $intro = Find-ParaExact $doc '本章依使用者操作順序說明各功能。'
  if ($null -ne $intro) { Set-ParaText $intro '本章依課程介面、語音寫入、聲紋篩選、投影片錨點、問答、課後輔助與同步說明各功能。' }

  $quiz = Find-ParaStarts $doc '複習測驗由 review-quiz 依筆記出題'
  if ($null -eq $quiz) { throw 'missing quiz sentence' }
  Set-ParaText $quiz '複習測驗由 review-quiz 依筆記出題，作答後回傳分數、理解程度與說明。出題與批改共用一條工作流。課堂摘要與複習測驗見圖4-12。'

  $manual = Find-ParaExact $doc '4.2.4 手動編輯'
  $voice = Find-ParaExact $doc '4.3 教師聲紋篩選機制'
  $ch44 = Find-ParaExact $doc '4.4 投影片擷取與錨點重映射'
  if ($null -eq $manual -or $null -eq $voice -or $null -eq $ch44) { throw 'missing move anchors' }
  if ($manual.Range.Start -gt $voice.Range.Start) {
    $move = $doc.Range($manual.Range.Start, $ch44.Range.Start)
    $move.Cut() | Out-Null
    $voice2 = Find-ParaExact $doc '4.3 教師聲紋篩選機制'
    $paste = $voice2.Range.Duplicate
    $paste.Collapse(1) | Out-Null
    $paste.Paste() | Out-Null
    Log 'MOVED MANUAL EDIT BEFORE 4.3'
  }
  $voice3 = Find-ParaExact $doc '4.3 教師聲紋篩選機制'
  $voice3.Style = '標題 2'
  Log 'PROMOTED 4.3 HEADING'

  foreach ($prefix in @('RQ2：', 'RQ3：')) {
    $p = Find-ParaStarts $doc $prefix
    if ($null -eq $p) { throw "missing $prefix" }
    $p.Style = '內文 (Web)'
  }
  Log 'FIXED RQ STYLES'

  $tbl = $doc.Tables.Item(1)
  Log ("TABLE1 rows={0} cols={1}" -f $tbl.Rows.Count, $tbl.Columns.Count)
  for ($r = 1; $r -le $tbl.Rows.Count; $r++) {
    $vals = @()
    for ($c = 1; $c -le $tbl.Columns.Count; $c++) {
      $vals += (($tbl.Cell($r, $c).Range.Text -replace "[\r\a]", '').Trim())
    }
    Log ("R{0}: {1}" -f $r, ($vals -join ' | '))
  }
  function Set-Cell($table, $r, $c, $text) {
    $cell = $table.Cell($r, $c).Range
    $cell.MoveEnd(1, -1) | Out-Null
    $cell.Text = $text
  }
  # Update remaining absolute negatives only when the cell is still the old short claim.
  for ($r = 1; $r -le $tbl.Rows.Count; $r++) {
    for ($c = 1; $c -le $tbl.Columns.Count; $c++) {
      $t = (($tbl.Cell($r, $c).Range.Text -replace "[\r\a]", '').Trim())
      if ($t -eq '無') { Set-Cell $tbl $r $c '未核對同等功能' }
      if ($t -eq '需手動排版') { Set-Cell $tbl $r $c '本次未核對段落級錨點' }
    }
  }
  Log 'UPDATED TABLE CELLS'

  $ref = Find-ParaStarts $doc '八、參考文獻'
  if ($null -eq $ref) { throw 'missing references heading' }
  $refText = Get-ParaText $ref
  if ($refText -ne '八、參考文獻') {
    Set-ParaText $ref '八、參考文獻'
    $ref.Style = '標題 1'
    Log 'SPLIT REFERENCE HEADING'
  }
  $bodyStyle = '內文 (Web)'
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $t = Get-ParaText $p
    if ($t -match '^\[\d+\]') {
      $p.Style = $bodyStyle
      $p.Range.Font.NameFarEast = '標楷體'
      $p.Range.Font.NameAscii = 'Times New Roman'
      $p.Range.Font.NameOther = 'Times New Roman'
      $p.Range.Font.Size = 14
      $p.Format.LineSpacingRule = 4
      $p.Format.LineSpacing = 24
    }
  }
  Log 'RESTYLED REFERENCES'

  $find = $doc.Content.Find
  foreach ($pair in @(
    @('[1]以', '[1] 以'),
    @('[2]的', '[2] 的'),
    @('[10]建立', '[10] 建立'),
    @('[12]提出', '[12] 提出'),
    @('[13]則以', '[13] 則以'),
    @('[15]則以', '[15] 則以'),
    @('[16]的', '[16] 的'),
    @('[18]以', '[18] 以'),
    @('[19]則以', '[19] 則以'),
    @('介面[11]', '介面 [11]'),
    @('內容[17]', '內容 [17]')
  )) {
    $find.Execute($pair[0], $false, $false, $false, $false, $false, $true, 1, $false, $pair[1], 2) | Out-Null
  }
  Log 'FIXED CITATION SPACING'

  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  foreach ($tof in $doc.TablesOfFigures) { $tof.Update() | Out-Null }
  $doc.Fields.Update() | Out-Null
  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  foreach ($tof in $doc.TablesOfFigures) { $tof.Update() | Out-Null }
  Log ("TOC={0} TOF={1}" -f $doc.TablesOfContents.Count, $doc.TablesOfFigures.Count)

  $doc.Repaginate()
  $doc.Save()
  $doc.ExportAsFixedFormat($Pdf, 17)
  Log ("SAVED PAGES={0} PARAS={1} TABLES={2} IMAGES={3}" -f $doc.ComputeStatistics(2), $doc.Paragraphs.Count, $doc.Tables.Count, $doc.InlineShapes.Count)
  $sec = $doc.Sections.Item(1).PageSetup
  Log ("MARGINS L={0:N2} R={1:N2} T={2:N2} B={3:N2} FOOTER={4:N2}" -f $sec.LeftMargin, $sec.RightMargin, $sec.TopMargin, $sec.BottomMargin, $sec.FooterDistance)
}
catch {
  Log ("ERROR: " + $_.Exception.Message)
  $doc.Close($false)
  $word.Quit()
  [System.IO.File]::WriteAllLines($Log, $lines, [System.Text.UTF8Encoding]::new($true))
  throw
}
$doc.Close($true)
$word.Quit()
[System.IO.File]::WriteAllLines($Log, $lines, [System.Text.UTF8Encoding]::new($true))
Write-Output 'DONE'
