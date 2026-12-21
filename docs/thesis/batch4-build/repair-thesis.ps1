$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Backup = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pre-batch4-repair.docx'
$Fig = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures'
$N8n = 'C:\intellect_archive_app\docs\thesis\figures'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
Copy-Item $Src $Backup -Force

function Find-Para($doc, [string]$exact) {
  foreach ($p in $doc.Paragraphs) {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t -eq $exact) { return $p }
  }
  return $null
}
function Find-ParaStarts($doc, [string]$prefix) {
  foreach ($p in $doc.Paragraphs) {
    $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
    if ($t.StartsWith($prefix)) { return $p }
  }
  return $null
}
function Set-ParaText($p, [string]$text) {
  $rng = $p.Range
  $rng.MoveEnd(1, -1) | Out-Null
  $rng.Text = $text
}
function Set-BodyFormat($p) {
  $p.Style = '內文 (Web)'
  $p.Range.Font.NameFarEast = '標楷體'
  $p.Range.Font.Name = 'Times New Roman'
  $p.Range.Font.Size = 14
  $p.Range.Font.Bold = 0
  $p.Format.LineSpacingRule = 4
  $p.Format.LineSpacing = 24
  $p.Format.SpaceBefore = 0
  $p.Format.SpaceAfter = 0
}
function Insert-After($p, [string]$text) {
  $rng = $p.Range
  $rng.Collapse(0)
  $rng.InsertAfter($text + "`r")
  $np = $p.Next()
  Set-BodyFormat $np
  return $np
}
function Replace-ImageBeforeCaption($doc, [string]$caption, [string]$path, [double]$widthCm) {
  $cap = Find-Para $doc $caption
  if (-not $cap) { throw "caption not found: $caption" }
  $prev = $cap.Previous()
  while ($prev -and $prev.Range.InlineShapes.Count -eq 0) { $prev = $prev.Previous() }
  if (-not $prev) { throw "image not found before $caption" }
  $shape = $prev.Range.InlineShapes.Item(1)
  $shape.Delete()
  $pic = $prev.Range.InlineShapes.AddPicture($path, $false, $true)
  $pic.LockAspectRatio = -1
  $pic.Width = $widthCm * 28.35
  $prev.Alignment = 1
  $prev.Format.KeepWithNext = -1
  $prev.Format.LineSpacingRule = 0
  $cap.Format.KeepTogether = -1
  $cap.Format.KeepWithNext = 0
}
function Insert-ImageBeforeCaption($doc, [string]$caption, [string]$path, [double]$widthCm) {
  $cap = Find-Para $doc $caption
  if (-not $cap) { throw "caption not found: $caption" }
  $rng = $cap.Range
  $rng.Collapse(1)
  $rng.InsertBefore("`r")
  $prev = $cap.Previous()
  $pic = $prev.Range.InlineShapes.AddPicture($path, $false, $true)
  $pic.LockAspectRatio = -1
  $pic.Width = $widthCm * 28.35
  $prev.Alignment = 1
  $prev.Format.KeepWithNext = -1
  $prev.Format.LineSpacingRule = 0
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)

# Remove misplaced chart images and restore the references heading.
for ($i = $doc.InlineShapes.Count; $i -ge 1; $i--) {
  $s = $doc.InlineShapes.Item($i)
  if ([Math]::Abs($s.Width - 419.6) -lt 2 -and [Math]::Abs($s.Height - 251.7) -lt 3) {
    $s.Delete()
  }
}
$refs = $null
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -match '參考文獻$') { $refs = $p; break }
}
if (-not $refs) { throw 'references heading not found' }
Set-ParaText $refs '八、參考文獻'
$refs.Style = '標題 1'
$refs.Range.Font.NameFarEast = '標楷體'
$refs.Range.Font.Name = 'Times New Roman'
$refs.Range.Font.Size = 16

# Restyle newly inserted tables so cells are not headings.
for ($ti = 5; $ti -le $doc.Tables.Count; $ti++) {
  $tb = $doc.Tables.Item($ti)
  $tb.Range.Style = '內文'
  $tb.Range.Font.NameFarEast = '標楷體'
  $tb.Range.Font.Name = 'Times New Roman'
  $tb.Range.Font.Size = 10
  $tb.Range.Font.Bold = 0
  $tb.Range.ParagraphFormat.LineSpacingRule = 0
  $tb.Range.ParagraphFormat.SpaceBefore = 0
  $tb.Range.ParagraphFormat.SpaceAfter = 0
  $tb.Rows.Item(1).Range.Font.Bold = 1
  $tb.AutoFitBehavior(2) | Out-Null
  $tb.PreferredWidthType = 2
  $tb.PreferredWidth = 100
  $tb.Rows.AllowBreakAcrossPages = 0
}

# Chapter 1 and literature consistency
Set-ParaText (Find-ParaStarts $doc '改善筆記整理效率。') '改善筆記整理效率。 以事件感知寫入處理辨識重送與修正，並在重新排版後對應投影片位置，以減少重複刪修與逐一重置教材的操作。'
Set-ParaText (Find-ParaStarts $doc 'RQ1-a（辨識與定稿）') 'RQ1-a（辨識與定稿）：課堂轉寫的字元錯誤率、漏句率與段落定稿延遲為何？本研究已完成以指定朗讀稿為參考的單人朗讀評估。真實課堂錄音、人工參考逐字稿、正式漏句率與聲學定稿延遲仍未完成。'
Set-ParaText (Find-ParaStarts $doc 'RQ1-b（文字去重）') 'RQ1-b（事件感知寫入）：如何區分確認重送、可靠更新與應同時保留的不同文字？歷史成對分類以模擬文字的精確率、召回率與 F1 評估；現行寫入另以指定案例檢查文字是否留在筆記中。'
Set-ParaText (Find-ParaStarts $doc '不同環節具有不同的分析單位。') '不同環節具有不同的分析單位。歷史成對分類評估相鄰輸出是否屬於同一句；現行寫入評估指定文字是否依事件規則留在筆記中；位置重映射評估模擬排版後的投影片是否落在預期段落邊界；來源解析分別評估標示能否對應至現存位置，以及該位置是否為預期的引用目標。真實音訊的轉寫與聲紋篩選、實際排版時的標記保留，以及引用的語意支持各需另外取得相應的驗證資料，不能以任一離線結果替代。'

# Formulas
$cer = Find-ParaStarts $doc '字元錯誤率定義為'
if ($cer) {
  $p1 = Insert-After $cer '字元錯誤率 CER = (S + D + I) / N。S 為替換次數，D 為刪除次數，I 為插入次數，N 為參考稿字元數。'
  $p2 = Insert-After $p1 '加權字元錯誤率 = 各次 (S + D + I) 合計 / 各次 N 合計。各次錯誤率平均為各次 CER 的算術平均。'
  $p3 = Insert-After $p2 '精確率 Precision = TP / (TP + FP)。召回率 Recall = TP / (TP + FN)。F1 = 2 × Precision × Recall / (Precision + Recall)。TP 為判為同一句且確實為同一句的對數，FP 為判為同一句但實際為不同句的對數，FN 為實際為同一句但未被判為同一句的對數。'
}

# Expand thin but required explanations
$p = Find-ParaStarts $doc '插入投影片或圖片時，使用者可從本機選擇檔案'
if ($p) {
  Set-ParaText $p '插入投影片或圖片時，使用者可從本機選擇檔案。現行版本另提供鏡頭拍攝，供電腦鏡頭或 USB 攝像頭對準投影片或白板後，把拍攝結果寫入同一條圖片插入流程。拍攝功能已實作，但未進行量化評估。教師聲紋篩選預設關閉。使用者開啟後，須按下「這是老師」建立聲紋參考。尚未建立參考、判定不確定、語音過短或比對失敗時，該句仍進入筆記。被排除的句子可從已過濾清單加回。這項功能是單句聲紋比對，不是把重疊語音拆成不同說話者。文字寫入現行規則依事件識別處理。不同事件新增段落。同一事件且文字相同的確認重送予以忽略。只有來源提供可靠且較新的版本時，才更新原段落。沒有可靠更新證據時，同一事件的不同文字兩段都保留。沒有確認事件識別時，若筆記中已有完全相同文字則忽略，否則新增段落。'
}
$p = Find-ParaStarts $doc '正式 18 次語音實驗的程式版本為 Git 提交 ecdf885。'
if ($p) {
  Set-ParaText $p '正式 18 次語音實驗的程式版本為 Git 提交 ecdf885。該版本已包含事件感知寫入與段落識別碼修正，專有名詞校正的中文門檻為 0.74。聲紋模型設定為 speechbrain/spkrec-ecapa-voxceleb。實驗前環境紀錄顯示，Windows 預設錄音裝置為「麥克風 (JAZZ-UB038)」；各次正式紀錄沒有再寫入當次實際選用的裝置名稱，因此不把麥克風型號寫成已逐次確認的實驗條件。其後加入的鏡頭拍攝不屬於該次實驗版本。工作目錄中的術語校正另有未提交修改，不屬於正式語音實驗版本。'
}
$p = Find-ParaStarts $doc '2026 年 12 月 20 日的寫入層測試'
if ($p) {
  $n = Insert-After $p '失敗案例包括：句尾延伸「作業系統的死結有」之後的「作業系統的死結有四個」只留下較短前句；錯字「思解」未被後句「死結」取代；「我們先看第一個例子」之後的「我們先看第二個例子」沒有留下；刻意重複的「請記住互斥」被捨棄。這次測試沒有呼叫 Chrome 的完整提交方法。'
}
$p = Find-ParaStarts $doc '會計稿的錯誤率高於另外兩科。'
if ($p) {
  Set-ParaText $p '會計稿的 OpenCC 加權錯誤率為 11.20%，高於作業系統稿的 7.09% 與計算機網路稿的 7.83%。第 4 次 OpenCC 錯誤率為 16.39%，是 Whisper 九次中最高的一次。現場筆記把部分專業詞寫成近音字，例如作業系統稿中的「死節」「搶佔」，以及會計稿中的「憤怒」「接待方向」。這些是觀察到的用字差異。正式實驗版本的中文校正門檻為 0.74，計分使用該次最終筆記文字。'
}
$p = Find-ParaStarts $doc 'Chrome 是備援路徑。'
if ($p) {
  $n = Insert-After $p 'Chrome 各學科 OpenCC 加權錯誤率為作業系統 43.10%、會計 33.33%、計算機網路 79.04%。網路稿的合計錯誤率被第 11 次與第 18 次拉高。'
}
$p = Find-ParaStarts $doc '12 月 10 日結果檔與已提交程式重跑的誤改率都是 0.0%。'
if ($p) {
  Set-ParaText $p '12 月 10 日結果檔與已提交程式重跑的誤改率都是 0.0%。已提交程式重跑中，中文 4 字以上另有 50.0% 被記為已補入名詞但範圍有誤，英文 4 字以上另有 2.9% 屬於同一類。未提交工作樹的誤改率為 1.8%，其中兩句正確句子被改動：「排程演算法決定下一個要執行的是哪一個行程」被改成「排程演算法決定下一個要執行緒是哪一個行程」；「如果要存取的頁面不在記憶體裡就會發生分頁錯誤」被改成「如果要存取的頁面不在記憶體裡就會發生分頁表誤」。未提交修改同時調整門檻與內建誤聽表，因此不能把 53.3% 完全歸因於單一門檻。測試詞彙與內建誤聽表可能重疊。正式語音實驗使用已提交規則。'
}
$p = Find-ParaStarts $doc '研究限制集中如下。'
if ($p) { Set-ParaText $p (($p.Range.Text -replace "[\r\a]", '').Trim() -replace '段落后', '段落後') }

# Chapter 7
Set-ParaText (Find-ParaStarts $doc '本研究完成一套以本機 Whisper') '本研究完成一套以本機 Whisper 為主要轉寫路徑、Chrome 為備援路徑的智慧課堂筆記系統。系統把課堂即時轉寫、投影片插入、課後整理與可溯源問答放在同一份筆記中。事件感知寫入使文字相似不再直接刪除段落。投影片位置以段落錨點保存，標記無法使用時以字元位置比例備援。問答來源可對應到筆記中的段落或投影片。鏡頭拍攝已實作，但未納入量化評估。'
Set-ParaText (Find-ParaStarts $doc '已完成的量化結果包括') '已完成的量化結果包括指定朗讀的端到端字元錯誤率、歷史成對分類、寫入層與事件感知案例、術語校正、錨點備援與來源定位。Whisper 九次的基本加權錯誤率為 10.56%，OpenCC 加權錯誤率為 8.49%；Chrome 九次分別為 51.17% 與 51.40%。這些結果分別對應不同實驗層級，不能合併成單一正確率，也不能寫成真實課堂的辨識結果。'
Set-ParaText (Find-ParaStarts $doc '正式語音實驗不是真實課堂') '正式語音實驗不是真實課堂，也沒有人工標註的實際口述稿。漏句率與聲學定稿延遲沒有列為正式結論。聲紋篩選尚未在多人情境驗證。模型排版後的標記保留率與引用語意支持尚未標註。系統也尚未進行學習成效實驗。既有編輯器截圖仍顯示「STT 重建」，尚未呈現「這是老師」與鏡頭拍攝，這些畫面保留為當時實作紀錄。'
Set-ParaText (Find-ParaStarts $doc '後續可在真實課堂蒐集錄音') '後續可在真實課堂蒐集錄音與參考逐字稿，評估主路徑與備援路徑。聲紋篩選可在含鄰近說話者的情境評估誤保留與誤排除。錨點可統計模型實際保留標記的比例。問答可人工標註引用是否支持回答。跨章節查詢、公開部署與使用者評測亦尚未完成。'

# Segment identifier note
$p = Find-ParaStarts $doc '章節內容在前端以 Chapter 物件表示'
if ($p) {
  $null = Insert-After $p '筆記段落識別碼由時間與本機流水號組成，避免瀏覽器同一毫秒內新增多段時共用同一編號。2026 年 12 月 21 日修正前，Chrome 試錄曾因重複識別碼出現畫面錯誤。該試錄不納入正式 18 次。'
}

# Figures
Replace-ImageBeforeCaption $doc '圖3-1 系統總體架構圖' (Join-Path $Fig 'fig3-1-architecture.png') 15.6
Replace-ImageBeforeCaption $doc '圖3-2 資料庫實體關聯圖' (Join-Path $Fig 'fig3-2-erd.png') 15.2
Replace-ImageBeforeCaption $doc '圖3-3 章節內容資料模型' (Join-Path $Fig 'fig3-3-datamodel.png') 15.2
Replace-ImageBeforeCaption $doc '圖3-4 n8n AI 工作流共通節點結構' (Join-Path $Fig 'fig3-4-n8n-pipeline.png') 15.6
Replace-ImageBeforeCaption $doc '圖3-5 n8n 文字類工作流實際節點（以可溯源問答為例）' (Join-Path $N8n 'shot-n8n-text-workflow.png') 15.6
Replace-ImageBeforeCaption $doc '圖3-6 n8n 投影片 OCR 工作流實際節點（process-image）' (Join-Path $N8n 'shot-n8n-process-image.png') 15.6
Replace-ImageBeforeCaption $doc '圖3-7 n8n 連結摘要工作流實際節點（process-link）' (Join-Path $N8n 'shot-n8n-process-link.png') 15.6
Replace-ImageBeforeCaption $doc '圖4-2 註冊與登入流程圖' (Join-Path $Fig 'fig4-2-auth-flow.png') 14.8
Replace-ImageBeforeCaption $doc '圖4-9 本機 Whisper 主路徑分段辨識流程圖' (Join-Path $Fig 'fig4-9-whisper-flow.png') 14.2
Replace-ImageBeforeCaption $doc '圖4-10 瀏覽器語音辨識備援的提交與事件寫入流程圖' (Join-Path $Fig 'fig4-10-chrome-flow.png') 15.6
Replace-ImageBeforeCaption $doc '圖4-11 教師聲紋篩選流程圖' (Join-Path $Fig 'fig4-11-voiceprint-flow.png') 14.5
Replace-ImageBeforeCaption $doc '圖4-13 雙層錨點重映射流程圖' (Join-Path $Fig 'fig4-13-anchor-remap.png') 14.5
Replace-ImageBeforeCaption $doc '圖4-14 字元比例錨點重映射示意圖（備援方法）' (Join-Path $Fig 'fig4-14-char-ratio.png') 15.4
Replace-ImageBeforeCaption $doc '圖4-16 可溯源問答序列圖' (Join-Path $Fig 'fig4-16-qa-sequence.png') 15.6
Replace-ImageBeforeCaption $doc '圖4-19 快速筆記儲存流程圖' (Join-Path $Fig 'fig4-19-quicknote-flow.png') 13.8
Replace-ImageBeforeCaption $doc '圖4-21 本機快取與雲端同步流程圖' (Join-Path $Fig 'fig4-21-sync-flow.png') 15.6

Insert-ImageBeforeCaption $doc '圖6-1 同一 10 案在事件感知決策修正前後的通過案數' (Join-Path $Fig 'chart-ten-cases.png') 14.8
Insert-ImageBeforeCaption $doc '圖6-2 Whisper 主路徑各學科 OpenCC 加權字元錯誤率' (Join-Path $Fig 'chart-whisper-subject.png') 14.8
Insert-ImageBeforeCaption $doc '圖6-3 Whisper 與 Chrome 的基本及 OpenCC 加權字元錯誤率' (Join-Path $Fig 'chart-cer.png') 14.8
Insert-ImageBeforeCaption $doc '圖6-4 三種錨點備援方法之完全正確率' (Join-Path $Fig 'chart-anchor.png') 14.8

# School format on styles. Cover paragraphs keep their existing direct sizes.
foreach ($name in @('標題 1', '標題 2', '標題 3')) {
  $st = $doc.Styles.Item($name)
  $st.Font.NameFarEast = '標楷體'
  $st.Font.Name = 'Times New Roman'
  $st.Font.Size = 16
  $st.ParagraphFormat.LineSpacingRule = 4
  $st.ParagraphFormat.LineSpacing = 24
}
foreach ($name in @('內文', '內文 (Web)')) {
  $st = $doc.Styles.Item($name)
  $st.Font.NameFarEast = '標楷體'
  $st.Font.Name = 'Times New Roman'
}
$doc.PageSetup.PaperSize = 7
$doc.PageSetup.TopMargin = 70.87
$doc.PageSetup.BottomMargin = 70.87
$doc.PageSetup.LeftMargin = 70.87
$doc.PageSetup.RightMargin = 70.87
$doc.PageSetup.FooterDistance = 42.52

foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "PAGES=$pages"
