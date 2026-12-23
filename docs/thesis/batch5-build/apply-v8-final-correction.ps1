$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8_final.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8_final.pdf'
$Fig = 'C:\intellect_archive_app\docs\thesis\batch5-build\figures'
$Log = 'C:\intellect_archive_app\docs\thesis\batch5-build\v8-final-correction-log.txt'
$MaxW = 448

function Log([string]$msg) {
  Add-Content -LiteralPath $Log -Value $msg -Encoding UTF8
  Write-Output $msg
}
function Get-ParaText($p) { return (($p.Range.Text -replace "[\r\a]", '').Trim()) }
function Find-Styled($doc, [string]$style, [string]$text) {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    if ($p.Style.NameLocal -eq $style -and (Get-ParaText $p) -eq $text) { return $p }
  }
  return $null
}
function Find-BodyStarts($doc, [string]$prefix) {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $style = $p.Style.NameLocal
    if ($style -like '目錄*') { continue }
    $t = Get-ParaText $p
    if ($t.StartsWith($prefix)) { return $p }
  }
  return $null
}
function Set-ParaText($p, [string]$text) {
  $r = $p.Range.Duplicate
  $r.MoveEnd(1, -1) | Out-Null
  $r.Text = $text
}
function Replace-CaptionImage($doc, [string]$caption, [string]$path, [double]$width) {
  $cap = Find-Styled $doc '圖標題' $caption
  if ($null -eq $cap) { throw "MISSING CAPTION $caption" }
  $prev = $cap.Previous()
  if ($null -eq $prev -or $prev.Range.InlineShapes.Count -lt 1) { throw "NO IMAGE BEFORE $caption" }
  $old = $prev.Range.InlineShapes.Item(1)
  $old.Delete()
  $pic = $prev.Range.InlineShapes.AddPicture($path, $false, $true)
  $pic.LockAspectRatio = $true
  $pic.Width = $width
  $prev.Format.Alignment = 1
  $prev.Format.KeepWithNext = $true
  $cap.Format.KeepTogether = $true
  Log ("REPLACED {0} W={1:N1} H={2:N1}" -f $caption, $pic.Width, $pic.Height)
}
function Insert-FigureAfter($doc, [string]$afterCaption, [string]$path, [string]$captionText, [double]$width) {
  $cap = Find-Styled $doc '圖標題' $afterCaption
  if ($null -eq $cap) { throw "MISSING INSERT ANCHOR $afterCaption" }
  $imgStyle = $cap.Previous().Style
  $capStyle = $cap.Style
  $range = $cap.Range.Duplicate
  $range.Collapse(0) | Out-Null
  $range.InsertParagraphAfter() | Out-Null
  $imgPara = $cap.Next()
  $imgPara.Style = $imgStyle
  $imgPara.Format.Alignment = 1
  $imgPara.Format.KeepWithNext = $true
  $pic = $imgPara.Range.InlineShapes.AddPicture($path, $false, $true)
  $pic.LockAspectRatio = $true
  $pic.Width = $width
  $range2 = $imgPara.Range.Duplicate
  $range2.Collapse(0) | Out-Null
  $range2.InsertParagraphAfter() | Out-Null
  $newCap = $imgPara.Next()
  $newCap.Style = $capStyle
  Set-ParaText $newCap $captionText
  $newCap.Format.Alignment = 1
  $newCap.Format.KeepTogether = $true
  Log ("INSERTED {0} W={1:N1} H={2:N1}" -f $captionText, $pic.Width, $pic.Height)
}
function Widen-Figure($doc, [string]$caption, [double]$width) {
  $cap = Find-Styled $doc '圖標題' $caption
  if ($null -eq $cap) { throw "MISSING CAPTION $caption" }
  $prev = $cap.Previous()
  if ($null -eq $prev -or $prev.Range.InlineShapes.Count -lt 1) { throw "NO IMAGE BEFORE $caption" }
  $pic = $prev.Range.InlineShapes.Item(1)
  $before = '{0:N1}x{1:N1}' -f $pic.Width, $pic.Height
  $pic.LockAspectRatio = $true
  if ($pic.Width -lt ($width - 1)) { $pic.Width = $width }
  $prev.Format.Alignment = 1
  $prev.Format.KeepWithNext = $true
  $cap.Format.KeepTogether = $true
  Log ("WIDEN {0} {1} -> {2:N1}x{3:N1}" -f $caption, $before, $pic.Width, $pic.Height)
}

if (Test-Path $Log) { Remove-Item $Log -Force }
Copy-Item -LiteralPath 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.pre-final-correction.docx' -Destination $Src -Force

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $false)
try {
  $cover = Get-ParaText $doc.Paragraphs.Item(1)
  if ($cover -ne '國立澎湖科技大學') { throw "COVER CHANGED BEFORE EDIT: $cover" }

  $abs = Find-BodyStarts $doc '以指定朗讀稿為參考的 18 次端到端字元錯誤率評估中'
  if ($null -eq $abs) { throw 'abstract result paragraph missing' }
  Set-ParaText $abs '以指定朗讀稿為參考的 18 次端到端字元錯誤率評估中，Whisper 九次的基本正規化加權錯誤率為 10.56%，OpenCC 正規化加權錯誤率為 8.49%；Chrome 九次分別為 51.17% 與 51.40%。事件感知寫入另以決策案例驗證，與上述語音評估不是同一組測試：同一 10 案由修正前 5 案通過變為修正後 10 案通過，此修正前版本是事件感知初版決策，不是原始寫入方法；其後 41 個決策案例通過。這些通過數是案例結果，不是真實語音辨識準確率。字元位置比例備援的錨點完全正確率為 65.9%～94.8%。指向不存在段落與不存在投影片的模擬來源各 30 筆，共 60 筆皆被過濾。'
  Log 'ABSTRACT RESULT UPDATED'

  $lim = Find-BodyStarts $doc '上述語音結果來自單人朗讀指定稿'
  if ($null -eq $lim) { throw 'abstract limit paragraph missing' }
  Set-ParaText $lim '上述語音結果來自單人朗讀指定稿，不是真實課堂，也不是人工標註的實際口述稿。決策案例的通過數也不是語音辨識準確率；其中 9 個 Chrome 回呼案例不是麥克風實測。錨點結果只代表備援方法，來源過濾也不等於引用支持回答。多人語音篩選、模型排版時的標記保留率，以及引用的語意支持，仍未完成驗證。'
  Log 'ABSTRACT LIMIT UPDATED'

  $n8n = Find-BodyStarts $doc '文字類工作流包含 ai-fix'
  if ($null -eq $n8n) { throw 'n8n body sentence missing' }
  $n8nText = Get-ParaText $n8n
  if ($n8nText -notlike '*三條實際節點見圖3-5。') { throw "UNEXPECTED N8N SENTENCE: $n8nText" }
  Set-ParaText $n8n ($n8nText.Replace('三條實際節點見圖3-5。', '文字類、投影片 OCR 與連結摘要的實際節點分別見圖3-5、圖3-6 與圖3-7。'))
  Log 'N8N BODY REF UPDATED'

  $syncBody = Find-BodyStarts $doc '章節內容同時保存在本機與雲端，如圖4-13。'
  if ($null -eq $syncBody) { throw 'sync body sentence missing' }
  Set-ParaText $syncBody ((Get-ParaText $syncBody).Replace('如圖4-13。', '如圖4-14。'))
  $syncCap = Find-Styled $doc '圖標題' '圖4-13 本機快取與雲端同步流程圖'
  if ($null -eq $syncCap) { throw 'sync caption missing' }
  Set-ParaText $syncCap '圖4-14 本機快取與雲端同步流程圖'
  Log 'SYNC FIGURE RENUMBERED TO 4-14'

  Replace-CaptionImage $doc '圖3-5 n8n 文字類、投影片 OCR 與連結摘要工作流實際節點' (Join-Path $Fig 'fig3-5-n8n-text.png') $MaxW
  Set-ParaText (Find-Styled $doc '圖標題' '圖3-5 n8n 文字類、投影片 OCR 與連結摘要工作流實際節點') '圖3-5 文字類工作流實際節點'
  Insert-FigureAfter $doc '圖3-5 文字類工作流實際節點' (Join-Path $Fig 'fig3-6-n8n-ocr.png') '圖3-6 投影片 OCR 工作流實際節點' $MaxW
  Insert-FigureAfter $doc '圖3-6 投影片 OCR 工作流實際節點' (Join-Path $Fig 'fig3-7-n8n-link.png') '圖3-7 連結摘要工作流實際節點' $MaxW

  $homeCap = Find-Styled $doc '圖標題' '圖4-1 首頁與「新增課程」'
  if ($null -eq $homeCap) { throw 'home caption missing' }
  Set-ParaText $homeCap '圖4-1 首頁'
  Log 'HOME CAPTION CORRECTED'

  Replace-CaptionImage $doc '圖4-12 課堂摘要與複習測驗' (Join-Path $Fig 'fig4-12-summary.png') $MaxW
  Set-ParaText (Find-Styled $doc '圖標題' '圖4-12 課堂摘要與複習測驗') '圖4-12 課堂摘要'
  Insert-FigureAfter $doc '圖4-12 課堂摘要' (Join-Path $Fig 'fig4-13-quiz.png') '圖4-13 複習測驗與批改結果' $MaxW

  $quizBody = Find-BodyStarts $doc '複習測驗由 review-quiz'
  if ($null -eq $quizBody) { throw 'quiz body sentence missing' }
  $quizText = Get-ParaText $quizBody
  if ($quizText -notlike '*課堂摘要與複習測驗見圖4-12。') { throw "UNEXPECTED QUIZ SENTENCE: $quizText" }
  Set-ParaText $quizBody ($quizText.Replace('課堂摘要與複習測驗見圖4-12。', '複習測驗與批改結果如圖4-13。'))
  Log 'QUIZ BODY REF UPDATED'

  $widen = @(
    '圖3-1 系統總體架構圖',
    '圖3-2 資料庫實體關聯圖',
    '圖3-3 章節內容資料模型',
    '圖3-4 n8n AI 工作流共通節點結構',
    '圖4-1 首頁',
    '圖4-2 課程詳情與章節列表',
    '圖4-3 智慧編輯器三欄介面',
    '圖4-4 本機 Whisper 主路徑分段辨識流程圖',
    '圖4-5 瀏覽器語音辨識備援的提交與事件寫入流程圖',
    '圖4-6 教師聲紋篩選流程圖',
    '圖4-7 錄音中插入投影片後，筆記本中語音與投影片交錯顯示',
    '圖4-8 雙層錨點重映射流程圖',
    '圖4-9 字元比例錨點重映射示意圖（備援方法）',
    '圖4-10 可溯源問答序列圖',
    '圖4-11 AI 回答附出處標籤與點擊跳轉',
    '圖4-14 本機快取與雲端同步流程圖',
    '圖6-1 Whisper 主路徑各學科 OpenCC 加權字元錯誤率',
    '圖6-2 Whisper 與 Chrome 的基本及 OpenCC 加權字元錯誤率',
    '圖6-3 三種錨點備援方法之完全正確率'
  )
  foreach ($caption in $widen) { Widen-Figure $doc $caption $MaxW }

  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  foreach ($tof in $doc.TablesOfFigures) { $tof.Update() | Out-Null }
  $doc.Fields.Update() | Out-Null
  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  foreach ($tof in $doc.TablesOfFigures) { $tof.Update() | Out-Null }
  $doc.Repaginate()
  $doc.Save()
  $doc.ExportAsFixedFormat($Pdf, 17)

  $coverAfter = Get-ParaText $doc.Paragraphs.Item(1)
  $ps = $doc.PageSetup
  Log ("COVER={0}" -f $coverAfter)
  Log ("PAGES={0} PARAS={1} TABLES={2} IMAGES={3} FIELDS={4} WORDS={5}" -f $doc.ComputeStatistics(2), $doc.Paragraphs.Count, $doc.Tables.Count, $doc.InlineShapes.Count, $doc.Fields.Count, $doc.ComputeStatistics(0))
  Log ("MARGIN_L={0:N2} R={1:N2} T={2:N2} B={3:N2} FOOTER={4:N2}" -f $ps.LeftMargin, $ps.RightMargin, $ps.TopMargin, $ps.BottomMargin, $ps.FooterDistance)
  $absPage = (Find-BodyStarts $doc '以指定朗讀稿為參考的 18 次').Range.Information(3)
  $kwPage = (Find-BodyStarts $doc '關鍵詞：').Range.Information(3)
  Log ("ABSTRACT_RESULT_PAGE={0} KEYWORD_PAGE={1}" -f $absPage, $kwPage)
}
finally {
  $doc.Close($true)
  $word.Quit()
}
