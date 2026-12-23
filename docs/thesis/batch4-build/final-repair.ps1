$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$Backup = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pre-batch4-final-repair.docx'
if (-not (Test-Path $Backup)) { Copy-Item $Src $Backup }

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

# Chart paragraphs were styled as figure captions, so the figure list copied the charts.
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($p.Style.NameLocal -eq '圖標題' -and $t -eq '/' -and $p.Range.InlineShapes.Count -gt 0) {
    $p.Style = '內文'
    $p.Alignment = 1
    $p.Format.LineSpacingRule = 0
    $p.Format.SpaceBefore = 6
    $p.Format.SpaceAfter = 0
    $p.KeepWithNext = -1
  }
}

for ($i = $doc.InlineShapes.Count; $i -ge 1; $i--) {
  $s = $doc.InlineShapes.Item($i)
  if ($s.Range.Information(3) -le 7) { $s.Delete() }
}

function Set-ShotWidth([string]$caption, [double]$widthCm) {
  foreach ($p in $doc.Paragraphs) {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t -ne $caption) { continue }
    $prev = $p.Previous()
    if ($prev -and $prev.Range.InlineShapes.Count -gt 0) {
      $pic = $prev.Range.InlineShapes.Item(1)
      $pic.LockAspectRatio = -1
      $pic.Width = $widthCm * 28.35
      $prev.Alignment = 1
      $prev.KeepWithNext = -1
      $prev.Format.LineSpacingRule = 0
    }
    $p.KeepWithNext = 0
  }
}
Set-ShotWidth '圖4-8 智慧編輯器三欄介面' 15.6
Set-ShotWidth '圖4-12 錄音中插入投影片後，筆記本中語音與投影片交錯顯示' 15.6
Set-ShotWidth '圖4-15 課堂摘要分頁' 13.2
Set-ShotWidth '圖4-17 AI 回答附出處標籤與點擊跳轉' 15.6
Set-ShotWidth '圖4-18 複習測驗與 AI 批改結果' 15.6

foreach ($p in $doc.Paragraphs) {
  if ($p.Style.NameLocal -eq '清單段落') {
    $p.Format.LineSpacingRule = 4
    $p.Format.LineSpacing = 24
    $p.Range.Font.Size = 14
    $p.Range.Font.NameFarEast = '標楷體'
    $p.Range.Font.Name = 'Times New Roman'
  }
}

$inRefs = $false
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '八、參考文獻') { $inRefs = $true; continue }
  if ($inRefs -and $t -match '^\[\d+\]') {
    $p.Range.Font.Size = 14
    $p.Range.Font.NameFarEast = '標楷體'
    $p.Range.Font.Name = 'Times New Roman'
    $p.Format.LineSpacingRule = 4
    $p.Format.LineSpacing = 24
  }
}

$newRefs = @(
  '[25] G. D. Abowd, "Classroom 2000: An experiment with the instrumentation of a living educational environment," IBM Systems Journal, vol. 38, no. 4, pp. 508-530, 1999.',
  '[26] H. Bu, J. Du, X. Na, B. Wu, and H. Zheng, "AISHELL-1: An open-source Mandarin speech corpus and a speech recognition baseline," in Proc. 20th Oriental COCOSDA, 2017, pp. 1-5.',
  '[27] B. Desplanques, J. Thienpondt, and K. Demuynck, "ECAPA-TDNN: Emphasized Channel Attention, Propagation and Aggregation in TDNN Based Speaker Verification," in Proc. Interspeech, 2020, pp. 3830-3834.',
  '[28] H. Bredin et al., "pyannote.audio: neural building blocks for speaker diarization," in Proc. IEEE ICASSP, 2020, pp. 7124-7128.',
  '[29] F. Wang, C.-W. Ngo, and T.-C. Pong, "Synchronization of lecture videos and electronic slides by video text analysis," in Proc. 11th ACM International Conference on Multimedia, 2003, pp. 315-318.'
)
$last = $doc.Paragraphs.Item($doc.Paragraphs.Count)
foreach ($ref in $newRefs) {
  $last.Range.InsertParagraphAfter()
  $last = $doc.Paragraphs.Item($doc.Paragraphs.Count)
  $last.Range.Text = $ref
  $last.Range.Font.Size = 14
  $last.Range.Font.NameFarEast = '標楷體'
  $last.Range.Font.Name = 'Times New Roman'
  $last.Format.LineSpacingRule = 4
  $last.Format.LineSpacing = 24
  $last.Range.ParagraphFormat.Alignment = 0
}

foreach ($tb in $doc.Tables) {
  $tb.Rows.Item(1).HeadingFormat = -1
  try { $tb.Rows.AllowBreakAcrossPages = 0 } catch {}
}
$pair = $doc.Tables.Item(8)
$pair.AllowAutoFit = $false
$pair.Columns.Item(1).Width = 150
$pair.Columns.Item(2).Width = 75
$pair.Columns.Item(3).Width = 75
$pair.Columns.Item(4).Width = 70
$pair.Columns.Item(5).Width = 80

foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "PAGES=$pages"
