$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $false)
function Get-ParaText($p) { return (($p.Range.Text -replace "[\r\a]", '').Trim()) }
function Replace-Exact([string]$old, [string]$new) {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $t = Get-ParaText $p
    if ($t -eq $old) {
      $r = $p.Range.Duplicate
      $r.MoveEnd(1, -1) | Out-Null
      $r.Text = $new
      Write-Output "REPLACED $old"
      return
    }
  }
  throw "NOT FOUND: $old"
}
try {
  Replace-Exact '可定位的出處以標籤列出，點擊後跳至筆記對應位置，如圖4-11。流程如圖4-10。' '問答流程如圖4-10。可定位的出處以標籤列出，點擊後跳至筆記對應位置，如圖4-11。'
  Replace-Exact '系統包含三條資料路徑。資料路徑在前端與 Supabase 之間讀寫課程、筆記與圖片。AI 路徑由前端送至 n8n，再呼叫 Gemini。就目前納入說明的七條 AI 工作流匯出檔而言，節點所宣告的外部憑證為 Gemini 相關設定，未見資料庫憑證；前端讀寫使用者資料仍直接對 Supabase 進行。語音路徑由前端將音訊送至本機語音伺服器，預設位址為本機語音服務位址。本機啟動腳本會在 n8n 或語音伺服器尚未執行時啟動對應服務，並在確認後開啟筆記程式；已在執行的服務則沿用。' '系統包含三條資料路徑。資料路徑在前端與 Supabase 之間讀寫課程、筆記與圖片。AI 路徑由前端送至 n8n，再呼叫 Gemini。就目前納入說明的七條 AI 工作流匯出檔而言，節點所宣告的外部憑證為 Gemini 相關設定，未見資料庫憑證；前端讀寫使用者資料仍直接對 Supabase 進行。語音路徑由前端將音訊送至本機語音伺服器，預設位址為本機語音服務位址。本機啟動腳本會在 n8n 或語音伺服器尚未執行時啟動對應服務，並在確認後開啟筆記程式；已在執行的服務則沿用。技術選型見表3-1。'
  Replace-Exact '資料庫包含三張資料表與一個圖片儲存桶，如圖3-2 所示。profiles 以 id 對應登入使用者；courses 與 chapter_contents 以 user_id 對應登入使用者。刪除帳號時，這三張表的對應資料列一併刪除。chapter_contents.course_id 僅保存課程識別字串，資料庫未將其設為指向 courses 的外鍵。' '資料庫包含三張資料表與一個圖片儲存桶，如圖3-2 與表3-2 所示。profiles 以 id 對應登入使用者；courses 與 chapter_contents 以 user_id 對應登入使用者。刪除帳號時，這三張表的對應資料列一併刪除。chapter_contents.course_id 僅保存課程識別字串，資料庫未將其設為指向 courses 的外鍵。'
  Replace-Exact '語料為 70 句模擬逐字稿，並產生 436 組成對樣本。正例是同一句的不同辨識版本，反例是不同句子。' '語料為 70 句模擬逐字稿，並產生 436 組成對樣本。正例是同一句的不同辨識版本，反例是不同句子。分類結果見表6-2。'
  Replace-Exact '正式實驗於 2026 年 12 月 21 日完成，共 18 次。稿 A、稿 B、稿 C 各對應 Whisper 3 次與 Chrome 3 次。試錄不納入這 18 次。正式紀錄即使出現辨識錯誤或停滯，仍保留計分。' '正式實驗於 2026 年 12 月 21 日完成，共 18 次。稿 A、稿 B、稿 C 各對應 Whisper 3 次與 Chrome 3 次。試錄不納入這 18 次。正式紀錄即使出現辨識錯誤或停滯，仍保留計分。各次錯誤率見表6-3。'
  Replace-Exact 'Whisper 是本系統的主要辨識路徑。九次基本正規化加權錯誤率為 10.56%，各次平均為 10.67%；OpenCC 正規化加權錯誤率為 8.49%，各次平均為 8.71%。OpenCC 錯誤以替換為主，合計替換 100、刪除 6、插入 3。' 'Whisper 是本系統的主要辨識路徑。九次基本正規化加權錯誤率為 10.56%，各次平均為 10.67%；OpenCC 正規化加權錯誤率為 8.49%，各次平均為 8.71%。OpenCC 錯誤以替換為主，合計替換 100、刪除 6、插入 3。各學科結果見表6-4 與圖6-1。'
  Replace-Exact 'Chrome 各學科 OpenCC 加權錯誤率為作業系統 43.10%、會計 33.33%、計算機網路 79.04%。網路稿的合計錯誤率被第 11 次與第 18 次拉高。' 'Chrome 各學科 OpenCC 加權錯誤率為作業系統 43.10%、會計 33.33%、計算機網路 79.04%。網路稿的合計錯誤率被第 11 次與第 18 次拉高。各次觀察見表6-5。'
  Replace-Exact '錨點完全正確，是指重映射後的段落位置與模擬排版後的正確段落位置相同。分析單位是每一個錨點。每情境 400 堂模擬課程、每堂 3 個錨點，因此每情境有 1200 個錨點。標記處理規則可由單元測試檢查；模型實際保留標記的能力與語意位置正確性沒有正式統計。' '錨點完全正確，是指重映射後的段落位置與模擬排版後的正確段落位置相同。分析單位是每一個錨點。每情境 400 堂模擬課程、每堂 3 個錨點，因此每情境有 1200 個錨點。標記處理規則可由單元測試檢查；模型實際保留標記的能力與語意位置正確性沒有正式統計。三種備援方法的結果見表6-8 與圖6-3。'
  Replace-Exact '來源定位正確，是指解析結果對應到預期的段落或投影片。分析單位是每一筆模擬來源。評估使用 30 個模擬章節。指向不存在投影片、不存在段落或無法辨識的來源，各 30 筆皆被過濾。' '來源定位正確，是指解析結果對應到預期的段落或投影片。分析單位是每一筆模擬來源。評估使用 30 個模擬章節。指向不存在投影片、不存在段落或無法辨識的來源，各 30 筆皆被過濾。結果摘要見表6-9。'

  $inserted654 = $false
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    if ((Get-ParaText $p) -eq '6.5.4 辨識結果比較與錯誤分析') {
      $ins = $p.Range.Duplicate
      $ins.Collapse(0) | Out-Null
      $ins.InsertAfter("兩條路徑的彙整結果見表6-6 與圖6-2。`r")
      $next = $p.Next()
      $next.Style = '內文 (Web)'
      $next.Range.Font.NameFarEast = '標楷體'
      $next.Range.Font.NameAscii = 'Times New Roman'
      $next.Range.Font.Size = 14
      $inserted654 = $true
      Write-Output 'INSERTED 6.5.4 CITATION'
      break
    }
  }
  if (-not $inserted654) { throw '6.5.4 heading not found' }

  $inserted53 = $false
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    if ($p.Style.NameLocal -eq '標題 2' -and (Get-ParaText $p) -eq '5.3 開發及實驗環境') {
      $ins = $p.Range.Duplicate
      $ins.Collapse(0) | Out-Null
      $ins.InsertAfter("開發與正式語音實驗環境見表5-2。`r")
      $next = $p.Next()
      $next.Style = '內文 (Web)'
      $next.Range.Font.NameFarEast = '標楷體'
      $next.Range.Font.NameAscii = 'Times New Roman'
      $next.Range.Font.Size = 14
      $inserted53 = $true
      Write-Output 'INSERTED 5.3 CITATION'
      break
    }
  }
  if (-not $inserted53) { throw '5.3 heading not found' }

  $cellFixed = $false
  foreach ($tbl in $doc.Tables) {
    foreach ($cell in $tbl.Range.Cells) {
      $ct = (($cell.Range.Text -replace "[\r\a]", '').Trim())
      if ($ct -eq 'Flutter（Dart SDK ^3.11.5）') {
        $cr = $cell.Range.Duplicate
        $cr.MoveEnd(1, -1) | Out-Null
        $cr.Text = 'Flutter Web（Dart SDK 約束 ^3.11.5；安裝版本見表5-2）'
        $cellFixed = $true
        Write-Output 'UPDATED TABLE 3-1 FLUTTER CELL'
      }
    }
  }
  if (-not $cellFixed) { throw 'Flutter cell not found' }

  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  $doc.Fields.Update() | Out-Null
  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  $doc.Repaginate()
  $doc.Save()
  $doc.ExportAsFixedFormat($Pdf, 17)
  Write-Output ("PAGES={0} PARAS={1} TABLES={2} IMAGES={3} WORDS={4}" -f $doc.ComputeStatistics(2), $doc.Paragraphs.Count, $doc.Tables.Count, $doc.InlineShapes.Count, $doc.ComputeStatistics(0))
}
finally {
  $doc.Close($true)
  $word.Quit()
}
