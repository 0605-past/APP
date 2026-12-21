$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$Fig = 'C:\intellect_archive_app\docs\thesis\batch5-build\figures'
$Log = 'C:\intellect_archive_app\docs\thesis\batch5-build\apply-v8-log.txt'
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

function Replace-Exact($doc, [string]$old, [string]$new) {
  $p = Find-ParaExact $doc $old
  if ($null -eq $p) { throw "MISSING EXACT: $old" }
  Set-ParaText $p $new
  Log "REPLACED: $($old.Substring(0, [Math]::Min(24, $old.Length)))"
}

function Replace-Starts($doc, [string]$prefix, [string]$new) {
  $p = Find-ParaStarts $doc $prefix
  if ($null -eq $p) { throw "MISSING START: $prefix" }
  Set-ParaText $p $new
  Log "REPLACED START: $prefix"
}

function Delete-Exact($doc, [string]$exact) {
  $p = Find-ParaExact $doc $exact
  if ($null -eq $p) { throw "MISSING DELETE: $exact" }
  $p.Range.Delete() | Out-Null
  Log "DELETED: $($exact.Substring(0, [Math]::Min(24, $exact.Length)))"
}

function Delete-Starts($doc, [string]$prefix) {
  $p = Find-ParaStarts $doc $prefix
  if ($null -eq $p) { throw "MISSING DELETE START: $prefix" }
  $p.Range.Delete() | Out-Null
  Log "DELETED START: $prefix"
}

function Delete-Figure($doc, [string]$caption) {
  $cap = Find-ParaExact $doc $caption
  if ($null -eq $cap) { throw "MISSING CAPTION: $caption" }
  $prev = $cap.Previous()
  if ($null -ne $prev -and $prev.Range.InlineShapes.Count -gt 0) {
    $prev.Range.Delete() | Out-Null
  }
  $cap2 = Find-ParaExact $doc $caption
  if ($null -ne $cap2) { $cap2.Range.Delete() | Out-Null }
  Log "DELETED FIGURE: $caption"
}

function Replace-Figure($doc, [string]$caption, [string]$path, [double]$maxWidth) {
  $cap = Find-ParaExact $doc $caption
  if ($null -eq $cap) { throw "MISSING CAPTION FOR IMAGE: $caption" }
  $prev = $cap.Previous()
  if ($null -eq $prev -or $prev.Range.InlineShapes.Count -lt 1) { throw "NO IMAGE BEFORE: $caption" }
  $old = $prev.Range.InlineShapes.Item(1)
  $width = [Math]::Min($maxWidth, $old.Width)
  $old.Delete()
  $pic = $prev.Range.InlineShapes.AddPicture($path, $false, $true)
  $pic.LockAspectRatio = $true
  $pic.Width = $width
  $prev.Format.KeepWithNext = $true
  $cap.Format.KeepTogether = $true
  Log ("REPLACED IMAGE: {0} W={1:N1} H={2:N1}" -f $caption, $pic.Width, $pic.Height)
}

function Replace-All($doc, [string]$old, [string]$new) {
  $find = $doc.Content.Find
  $find.ClearFormatting() | Out-Null
  $find.Replacement.ClearFormatting() | Out-Null
  $ok = $find.Execute($old, $false, $false, $false, $false, $false, $true, 1, $false, $new, 2)
  Log "FIND $old -> $new : $ok"
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $false)
try {
  Replace-Starts $doc '本研究以本機 Whisper 主路徑的指定朗讀評估' '已完成的量化項目包括指定朗讀評估、事件感知寫入案例、錨點備援重映射與來源解析。真實課堂辨識、漏句率、聲學定稿延遲、多人聲紋篩選、模型標記保留與引用語意支持，仍列為後續驗證。'

  Replace-Exact $doc '一般筆記軟體（OneNote、Notion）' 'OneNote 與 Notion'
  Replace-Exact $doc '語音轉文字工具（Otter.ai）' 'Otter.ai'
  Replace-Exact $doc '文件型 AI 知識庫（NotebookLM）' 'Gemini Notebook（原 NotebookLM）'
  Replace-Exact $doc '無或需外掛' '依方案而異'
  Replace-Exact $doc '部分支援' '會議畫面可擷取'
  Replace-Exact $doc '無（需事先上傳）' '需先加入來源'
  Replace-Exact $doc '自行建資料夾' '可自行建立筆記本或頁面'
  Replace-Exact $doc '以錄音檔為單位' '以對話紀錄為單位'
  Replace-Exact $doc '以筆記本為單位' '以筆記本為單位'
  Replace-Exact $doc '部分' '可查詢會議內容'
  Replace-Exact $doc '有（指向文件）' '有（指向已加入來源）'
  Replace-Exact $doc '需上傳文件' '可上傳文件或圖片'
  Replace-Starts $doc '註：第三方工具之描述' '註：第三方工具依 2026 年 12 月 21 日查閱的官方說明比較。OneNote 聽寫可即時轉文字，需 Microsoft 365 與網路 [4]。Word 的 Transcribe 是另一項錄音轉錄功能，不與 OneNote 聽寫合併計算 [5]。Notion Notetaker 可做會議轉錄，需 Business、Enterprise 或符合條件的行動方案 [6]。Otter.ai 可即時轉錄，投影片擷取適用於會議畫面分享，不是段落級插入錨點 [7][8]。notebooklm.google 於查閱當日寫明 NotebookLM 自 2026 年 7 月起稱為 Gemini Notebook，並表示兩者為同一產品；問答前需先加入來源 [9]。本表不把未核對的功能寫成沒有。'

  Replace-Starts $doc 'Levenshtein 編輯距離以最少的插入' 'Levenshtein 編輯距離以最少的插入、刪除與替換次數衡量兩個字串的差異 [14]。早期方法以字串長度正規化的編輯距離，配合包含關係、共同前綴與長度等規則，判斷相鄰文字是否為同一句的重複輸出或修正。這組規則是歷史分類方法，評估對象是兩段文字是否視為同一句，不是現行寫入規則。'
  Replace-Starts $doc '字面相似不等同於語句相同。' '字面相似不等同於語句相同。兩句只替換一個術語時，可能是不同內容；同一句被辨識成多個錯字時，相似度又可能偏低。歷史分類以同一句的不同輸出為正例、不同句為反例。現行 Chrome 備援只在暫存階段使用相似度，判斷新結果是否仍屬同一句預覽，或是否仍帶有已提交前綴。相似度本身不直接刪除或覆蓋已寫入的筆記段落。現行寫入依事件識別決定新增、忽略、更新或保留衝突；沒有確認事件識別時，才另外檢查筆記中是否已有完全相同文字。'
  Replace-Starts $doc '上述研究分別提供語音輸入、文字比較' '上述研究分別提供語音輸入、文字比較、多媒體關聯及來源評估的方法。本研究所處理的是這些方法在可編輯課堂筆記中的銜接：先以事件感知寫入處理辨識重送與修正，再維持投影片在重新分段後的相對位置，最後讓生成回答可回查到同一份筆記。文字相似度保留為歷史方法與 Chrome 暫存判斷，不是現行主要寫入規則。研究定位在課堂工作情境與各環節的整合，不由個別案例推論其他系統的功能缺口。'

  Replace-Starts $doc '前端以 Flutter 開發並編譯為 Web' '前端以 Flutter 開發並編譯為 Web [20]，採 MVVM 分層，包含登入、首頁、課程詳情、智慧編輯器與複習測驗。資料層使用 Supabase 的帳號驗證、PostgreSQL 與檔案儲存 [21][22]，由前端直接存取。AI 功能由本機 n8n 工作流編排 [23]，各功能對應一條工作流，以 Webhook 接收前端請求後呼叫 Gemini 2.5 Flash [24]，並回傳 JSON。語音層在本機執行：瀏覽器將錄音中的音訊分段上傳至語音伺服器，由伺服器依停頓或長度上限完成分段辨識；若啟用教師聲紋篩選，同一段音訊亦用於聲紋比對。'
  Replace-Starts $doc '系統包含三條資料路徑。' '系統包含三條資料路徑。資料路徑在前端與 Supabase 之間讀寫課程、筆記與圖片。AI 路徑由前端送至 n8n，再呼叫 Gemini。就目前納入說明的七條 AI 工作流匯出檔而言，節點所宣告的外部憑證為 Gemini 相關設定，未見資料庫憑證；前端讀寫使用者資料仍直接對 Supabase 進行。語音路徑由前端將音訊送至本機語音伺服器，預設位址為本機語音服務位址。本機啟動腳本會在 n8n 或語音伺服器尚未執行時啟動對應服務，並在確認後開啟筆記程式；已在執行的服務則沿用。'
  Replace-Starts $doc '本機語音伺服器在場次結束且已接收音訊長於 2 秒時' '本機語音伺服器在場次結束且已接收音訊長於 2 秒時，將整場音訊寫成 WAV，預設目錄為本機場次錄音目錄。此保存不需使用者另行勾選。瀏覽器另提供預設關閉的錄音保存；僅在使用者開啟後，結束時下載瀏覽器錄得的音訊檔，該檔不會寫入伺服器目錄。兩者的保存位置與觸發條件不同。'
  Replace-Exact $doc 'SpeechSegment：一段文字及其建立時間。來源可為語音、手動輸入或自動排版。' 'SpeechSegment：一段文字及其建立時間。來源可為語音、手動輸入或自動排版。執行期可另帶 sessionId、source、eventId、eventRevision、audioStart、audioEnd、userEdited 與 asrText。'
  $anchor = Find-ParaExact $doc '另保留舊式 images 欄位、generatedOutputTool 與 lastUpdated。NoteBlock 另有 status、storageUrl 與 order。區塊類型在資料模型中包含文字、圖片、連結、音訊與影片；目前筆記插入主要使用圖片與連結。'
  if ($null -eq $anchor) { throw 'MISSING MODEL TAIL' }
  $ins = $anchor.Range.Duplicate
  $ins.Collapse(0) | Out-Null
  $ins.InsertAfter("持久化時，SpeechSegment.toJson 固定寫出 id、content、status 與 createdAt；sessionId、source、eventId、eventRevision、audioStart、audioEnd 只在有值時寫出，userEdited 只在為真時寫出。fromJson 可讀入 asrText，但現行 toJson 不寫出 asrText。本機快取以 chapter_contents_v1 保存 Chapter.toJson，預設包含影像位元資料。雲端 upsert 把 segments 的 toJson 結果與不含影像位元的 blocks 寫入 chapter_contents.content。事件關閉紀錄只留在編輯器記憶體，重新載入後清除。雲端資料表沒有為這些欄位另建欄位，它們位於 content JSON。`r")
  Log 'INSERTED persistence paragraph'

  Replace-Starts $doc '文字類工作流包含 ai-fix' '文字類工作流包含 ai-fix、generate-summary、chat-with-chapter、review-quiz 與 suggest-terms。流程為 Webhook → Build Prompt → AI Agent → Format Response → Respond to Webhook。process-image 以 HTTP 呼叫 Gemini 影像介面。process-link 先擷取頁面，再決定是否呼叫模型。三條實際節點見圖3-5。'
  Replace-Starts $doc 'process-image 以 HTTP 呼叫 Gemini 影像介面' '前端送出圖片的 Base64 與檔名。Web 與桌面選圖保留原始位元組，前端沒有將所有影像統一轉成 JPEG。工作流仍將 mime_type 固定寫為 image/jpeg。若上傳檔案並非 JPEG，模型端收到的類型標示可能與實際位元組不一致。'
  Replace-Starts $doc 'process-link 先擷取頁面，再決定是否呼叫模型' 'process-link 的擷取逾時為 20 秒。狀態碼大於或等於 400，或內文少於 200 字且網頁描述少於 80 字時，直接回報無法讀取。可讀內文最多保留 12000 字。'

  Replace-Exact $doc '4.1 註冊與登入' '4.1 課程管理與智慧筆記介面'
  Replace-Starts $doc '未登入時顯示登入頁' '未登入時顯示登入頁。註冊後，使用者輸入電子郵件中的驗證碼開通帳號，資料庫同時建立 profile。忘記密碼時亦以驗證碼重設。登入後，對 Supabase 的請求夾帶登入權杖。登出時清除課程目錄與最近上課紀錄；章節內容快取不在此流程中刪除。'
  Replace-Exact $doc '4.2 課程建立與章節新增' '4.2 即時語音辨識與事件感知寫入'
  Replace-Starts $doc '首頁列出課程，如圖4-3。' '首頁列出課程，如圖4-3。新增課程分為兩步：先輸入名稱、學期、描述與授課語言；第二步可依課程名稱請求專有名詞建議。建議失敗時可留空。章節分為即時上課、課後整理與複習瀏覽三種模式，章節列表如圖4-6。進入章節後開啟智慧編輯器，如圖4-8。'
  # The course paragraph now sits under the renamed 4.2 heading. Move it back by rewriting headings after content is stable.
  Replace-Exact $doc '4.3 即時語音辨識與分段（RQ1）' '4.3 教師聲紋篩選機制'
  Replace-Exact $doc '4.3.1 基於本機 Whisper 之即時分段語音辨識' '4.2.1 基於本機 Whisper 之即時分段語音辨識'
  Replace-Starts $doc '若語音伺服器未啟動，或 Whisper 無法使用' '開始錄音時，系統先嘗試啟動本機 Whisper。若未提供語音場次、目前不是 Web、場次建立失敗，或伺服器啟動回傳錯誤，才改用 Chrome 備援並提示原因。錄音中若輪詢連續失敗，系統提示與伺服器失去連線並暫停，不會在錄音中途改切 Chrome。'
  Replace-Exact $doc '4.3.2 瀏覽器語音辨識備援的提交與事件寫入' '4.2.2 瀏覽器語音辨識備援的提交與事件寫入'
  Replace-Starts $doc '修改前寫入層在 13 個指定案例中通過 5 案。' '修改前寫入層、同一 10 案、41 個決策案例與 9 個 Chrome 回呼案例的數字見第六章。各組案例不是同一統計母體。回呼案例不是麥克風實測。'
  Delete-Starts $doc '事件感知修正後，同一組 10 案'
  Delete-Starts $doc '其後邊界修正的 41 個決策案例'
  Delete-Starts $doc '近似重複的條件為：'
  Delete-Starts $doc '同句修正的條件為：'
  Delete-Starts $doc '重述折疊只檢查最近 8 秒內提交的行。'
  Delete-Starts $doc '斷尾合併須同時符合：'
  Delete-Starts $doc '以下以兩組文字說明提交順序'
  Delete-Starts $doc '歷史案例仍可說明舊規則的限制。'
  Delete-Starts $doc '另一歷史案例是「作業系統的思解有四個」'
  Replace-Exact $doc '4.3.3 專有名詞校正' '4.2.3 專有名詞校正'
  Replace-Exact $doc '4.3.4 教師聲紋篩選' '4.3 教師聲紋篩選機制'
  # There are now two identical 4.3 headings if the old 4.3 heading was already renamed. Fix later by unique text.
  Replace-Exact $doc '4.3.5 手動編輯' '4.2.4 手動編輯'
  Replace-Exact $doc '4.4 投影片插入、錨點與 OCR' '4.4 投影片擷取與錨點重映射'
  Replace-Exact $doc '4.5 自動排版與錨點保持（RQ2）' '4.4.1 自動排版與錨點保持（RQ2）'
  Replace-Exact $doc '4.6 課堂摘要' '4.6.1 課堂摘要'
  Replace-Exact $doc '4.7 基於課堂筆記上下文之可溯源生成式問答（RQ3）' '4.5 可溯源生成式問答（RQ3）'
  Replace-Exact $doc '4.8 複習測驗' '4.6.2 複習測驗'
  Replace-Starts $doc '複習測驗由 review-quiz 依筆記出題' '複習測驗由 review-quiz 依筆記出題，作答後回傳分數、理解程度與說明，如圖4-18。出題與批改共用一條工作流。課堂摘要與複習測驗合為圖4-15。'
  Replace-Exact $doc '4.9 快速筆記' '4.6.3 快速筆記'
  Replace-Starts $doc '快速筆記在草稿期間不寫入章節快取或雲端。' '快速筆記在草稿期間不寫入章節快取或雲端。離開時選擇存入課程與章節。存入已有內容的章節時，草稿接在原內容之後，錨點同步位移。'
  Replace-Exact $doc '4.10 本機快取與雲端同步' '4.7 本機快取與雲端同步'

  Replace-Starts $doc '插入投影片或圖片時，使用者可從本機選擇檔案。' '插入投影片或圖片時，使用者可從本機選擇檔案。現行版本另提供鏡頭拍攝，供電腦鏡頭或 USB 攝像頭對準投影片或白板後，把拍攝結果寫入同一條圖片插入流程。拍攝功能已實作，但未進行量化評估。教師聲紋篩選預設關閉，細節見第四章。文字寫入的現行規則依事件識別處理，細節見第四章與第六章。'
  Replace-Starts $doc '第四章所附畫面為系統實際操作截圖' '第四章保留首頁、章節列表、編輯器、投影片插入、摘要、問答、測驗與同步流程等實際畫面。登入、課程精靈、新增章節與快速筆記對話框改以文字說明。部分既有截圖仍顯示「STT 重建」，與目前介面的「STT 重連」不一致；編輯器截圖也尚未呈現「這是老師」與鏡頭拍攝。這些畫面保留為當時實作紀錄，不以重繪介面代替。競賽期間曾以海報與現場解說展示系統流程。該次展示不是第六章的量化實驗。'

  Delete-Exact $doc '字元錯誤率 CER = (S + D + I) / N。S 為替換次數，D 為刪除次數，I 為插入次數，N 為參考稿字元數。'
  Delete-Exact $doc '加權字元錯誤率 = 各次 (S + D + I) 合計 / 各次 N 合計。各次錯誤率平均為各次 CER 的算術平均。'
  Replace-Starts $doc '歷史成對分類使用精確率、召回率與 F1。' '歷史成對分類使用精確率、召回率與 F1。精確率為判為同一句且確實為同一句的比例，召回率為同一句樣本中被判為同一句的比例，F1 為兩者的調和平均。相似度公式見 4.2.2。'

  Replace-Starts $doc '本研究完成一套以本機 Whisper 為主要轉寫路徑' '本研究完成一套以本機 Whisper 為主要轉寫路徑、Chrome 為備援路徑的智慧課堂筆記系統。系統把課堂即時轉寫、投影片插入、課後整理與可溯源問答放在同一份筆記中。事件感知寫入使文字相似不再直接刪除段落。投影片位置以段落錨點保存，標記無法使用時以字元位置比例備援。問答來源可對應到筆記中的段落或投影片。鏡頭拍攝已實作，但未納入量化評估。'
  $c2 = Find-ParaStarts $doc '已完成的量化結果包括指定朗讀的端到端字元錯誤率'
  if ($null -eq $c2) { throw 'MISSING CONCLUSION 2' }
  Set-ParaText $c2 'RQ1：指定朗讀的端到端字元錯誤率已完成。Whisper 九次的基本加權錯誤率為 10.56%，OpenCC 加權錯誤率為 8.49%；Chrome 九次分別為 51.17% 與 51.40%。這是單人朗讀指定稿，不是真實課堂。事件感知寫入屬部分驗證：歷史 13 案通過 5 案；同一 10 案由 5 案通過變為 10 案通過，但這 10 案的修改前版本是事件感知初版決策，不是原始 13 案方法；其後 41 個決策案例通過；9 個 Chrome 回呼案例不是麥克風實測。歷史成對分類 F1 為 0.923，只描述改善前的分類規則。RQ1-c 的多人聲紋篩選尚未驗證。真實課堂、漏句率與聲學定稿延遲亦未完成。'
  $ins2 = $c2.Range.Duplicate
  $ins2.Collapse(0) | Out-Null
  $ins2.InsertAfter("RQ2：位置標記規則已能在標記數量與順序正確時重映射錨點，但模型實際保留標記的比例尚未統計，因此只屬部分驗證。字元位置比例備援的完全正確率為 65.9%～94.8%。這是模擬排版下的備援位置結果，不是語意對齊。`rRQ3：模擬來源的存在性過濾與定位已完成。指向不存在段落與不存在投影片的來源各 30 筆皆被過濾。來源可定位，不代表引用內容支持回答。RQ3-c 的語意支持尚未人工標註。`r")
  Log 'INSERTED RQ answers'

  # Citations: replace author-year with IEEE numbers after product citations are inserted.
  Replace-All $doc '（Radford 等，2023）' '[1]'
  Replace-All $doc '（Abowd，1999）' '[2]'
  Replace-All $doc '（Kasneci 等，2023）' '[3]'
  Replace-All $doc 'Radford 等（2023）' 'Radford 等 [1]'
  Replace-All $doc 'Bu 等（2017）' 'Bu 等 [10]'
  Replace-All $doc '（Web Speech API 社群草案，2026）' '[11]'
  Replace-All $doc 'Desplanques 等（2020）' 'Desplanques 等 [12]'
  Replace-All $doc 'Bredin 等（2020）' 'Bredin 等 [13]'
  Replace-All $doc '（Levenshtein，1966）' '[14]'
  Replace-All $doc 'Abowd（1999）' 'Abowd [2]'
  Replace-All $doc 'Wang、Ngo 與 Pong（2003）' 'Wang、Ngo 與 Pong [15]'
  Replace-All $doc 'Lewis 等（2020）' 'Lewis 等 [16]'
  Replace-All $doc '（Ji 等，2023）' '[17]'
  Replace-All $doc 'Rashkin 等（2023）' 'Rashkin 等 [18]'
  Replace-All $doc 'Gao 等（2023）' 'Gao 等 [19]'

  # Figures
  Replace-Figure $doc '圖3-1 系統總體架構圖' (Join-Path $Fig 'fig3-1-architecture.png') 442
  Replace-Figure $doc '圖3-2 資料庫實體關聯圖' (Join-Path $Fig 'fig3-2-erd.png') 442
  Replace-Figure $doc '圖3-3 章節內容資料模型' (Join-Path $Fig 'fig3-3-datamodel.png') 442
  Replace-Figure $doc '圖3-5 n8n 文字類工作流實際節點（以可溯源問答為例）' (Join-Path $Fig 'fig3-5-n8n-workflows.png') 430
  $cap35 = Find-ParaExact $doc '圖3-5 n8n 文字類工作流實際節點（以可溯源問答為例）'
  Set-ParaText $cap35 '圖3-5 n8n 文字類、投影片 OCR 與連結摘要工作流實際節點'
  Delete-Figure $doc '圖3-6 n8n 投影片 OCR 工作流實際節點（process-image）'
  Delete-Figure $doc '圖3-7 n8n 連結摘要工作流實際節點（process-link）'
  Delete-Figure $doc '圖4-1 登入頁面'
  Delete-Figure $doc '圖4-2 註冊與登入流程圖'
  Delete-Figure $doc '圖4-4 新增課程精靈－步驟一'
  Delete-Figure $doc '圖4-5 新增課程精靈－步驟二（專有名詞）'
  Delete-Figure $doc '圖4-7 新增章節（選擇章節模式）'
  Replace-Figure $doc '圖4-9 本機 Whisper 主路徑分段辨識流程圖' (Join-Path $Fig 'fig4-3-whisper-flow.png') 430
  Replace-Figure $doc '圖4-10 瀏覽器語音辨識備援的提交與事件寫入流程圖' (Join-Path $Fig 'fig4-4-chrome-flow.png') 430
  Replace-Figure $doc '圖4-15 課堂摘要分頁' (Join-Path $Fig 'fig4-11-after-class.png') 420
  $cap415 = Find-ParaExact $doc '圖4-15 課堂摘要分頁'
  Set-ParaText $cap415 '圖4-15 課堂摘要與複習測驗'
  Delete-Figure $doc '圖4-18 複習測驗與 AI 批改結果'
  Delete-Figure $doc '圖4-19 快速筆記儲存流程圖'
  Delete-Figure $doc '圖4-20 快速筆記儲存位置選擇對話框'
  Delete-Figure $doc '圖6-1 同一 10 案在事件感知決策修正前後的通過案數'

  # Move QA section before after-class summary.
  $qa = Find-ParaExact $doc '4.5 可溯源生成式問答（RQ3）'
  $quiz = Find-ParaExact $doc '4.6.2 複習測驗'
  $sum = Find-ParaExact $doc '4.6.1 課堂摘要'
  if ($null -eq $qa -or $null -eq $quiz -or $null -eq $sum) { throw 'MOVE ANCHORS MISSING' }
  $move = $doc.Range($qa.Range.Start, $quiz.Range.Start)
  $move.Cut() | Out-Null
  $sum2 = Find-ParaExact $doc '4.6.1 課堂摘要'
  $paste = $sum2.Range.Duplicate
  $paste.Collapse(1) | Out-Null
  $paste.Paste() | Out-Null
  Log 'MOVED QA SECTION'

  $h46 = Find-ParaExact $doc '4.6.1 課堂摘要'
  $newH = $h46.Range.Duplicate
  $newH.Collapse(1) | Out-Null
  $newH.InsertBefore("4.6 課後學習輔助功能`r")
  $inserted = $h46.Previous()
  $inserted.Style = '標題 2'
  Log 'INSERTED 4.6 HEADING'

  # Demote subsection headings locally.
  foreach ($pair in @(
    @('4.4.1 自動排版與錨點保持（RQ2）', '標題 3'),
    @('4.6.1 課堂摘要', '標題 3'),
    @('4.6.2 複習測驗', '標題 3'),
    @('4.6.3 快速筆記', '標題 3')
  )) {
    $hp = Find-ParaExact $doc $pair[0]
    if ($null -eq $hp) { throw "MISSING HEADING $($pair[0])" }
    $hp.Style = $pair[1]
  }

  # Remove the leftover old 4.2 heading by restoring course heading structure.
  # Current mistaken order: 4.1 course, login text, 4.2 speech heading, course text, figures, 4.3 voice heading, speech intro.
  # Fix by renaming the speech heading back after moving course paragraph is unnecessary if I rename:
  $speechHead = Find-ParaExact $doc '4.2 即時語音辨識與事件感知寫入'
  $voiceHead = Find-ParaExact $doc '4.3 教師聲紋篩選機制'
  if ($null -ne $speechHead) { Set-ParaText $speechHead '課程建立與章節新增' ; $speechHead.Style = '內文 (Web)' }
  if ($null -ne $voiceHead) { Set-ParaText $voiceHead '4.2 即時語音辨識與事件感知寫入' }
  $voice2 = Find-ParaExact $doc '4.3 教師聲紋篩選機制'
  if ($null -eq $voice2) {
    $vh = Find-ParaStarts $doc '教師聲紋篩選為可選功能'
    $before = $vh.Range.Duplicate
    $before.Collapse(1) | Out-Null
    $before.InsertBefore("4.3 教師聲紋篩選機制`r")
    $vh.Previous().Style = '標題 2'
  }

  # Renumber figures from high to low via temporary tokens.
  $map = @(
    @('圖4-21', '圖TMP13'), @('圖4-17', '圖TMP11'), @('圖4-16', '圖TMP10'), @('圖4-15', '圖TMP12'),
    @('圖4-14', '圖TMP09'), @('圖4-13', '圖TMP08'), @('圖4-12', '圖TMP07'), @('圖4-11', '圖TMP06'),
    @('圖4-10', '圖TMP05'), @('圖4-9', '圖TMP04'), @('圖4-8', '圖TMP03'), @('圖4-6', '圖TMP02'),
    @('圖4-3', '圖TMP01'), @('圖6-4', '圖TMP63'), @('圖6-3', '圖TMP62'), @('圖6-2', '圖TMP61')
  )
  foreach ($m in $map) { Replace-All $doc $m[0] $m[1] }
  $back = @(
    @('圖TMP01', '圖4-1'), @('圖TMP02', '圖4-2'), @('圖TMP03', '圖4-3'), @('圖TMP04', '圖4-4'),
    @('圖TMP05', '圖4-5'), @('圖TMP06', '圖4-6'), @('圖TMP07', '圖4-7'), @('圖TMP08', '圖4-8'),
    @('圖TMP09', '圖4-9'), @('圖TMP10', '圖4-10'), @('圖TMP11', '圖4-11'), @('圖TMP12', '圖4-12'),
    @('圖TMP13', '圖4-13'), @('圖TMP61', '圖6-1'), @('圖TMP62', '圖6-2'), @('圖TMP63', '圖6-3')
  )
  foreach ($m in $back) { Replace-All $doc $m[0] $m[1] }

  # References
  $refHead = Find-ParaExact $doc '八、參考文獻'
  if ($null -eq $refHead) { throw 'MISSING REF HEAD' }
  $refRange = $doc.Range($refHead.Range.End, $doc.Content.End)
  $refRange.Delete() | Out-Null
  $refs = @(
    '[1] A. Radford, J. W. Kim, T. Xu, G. Brockman, C. McLeavey, and I. Sutskever, "Robust Speech Recognition via Large-Scale Weak Supervision," in Proc. 40th Int. Conf. Machine Learning, PMLR, vol. 202, pp. 28492-28518, 2023.',
    '[2] G. D. Abowd, "Classroom 2000: An experiment with the instrumentation of a living educational environment," IBM Systems Journal, vol. 38, no. 4, pp. 508-530, 1999, doi: 10.1147/sj.384.0508.',
    '[3] E. Kasneci et al., "ChatGPT for good? On opportunities and challenges of large language models for education," Learning and Individual Differences, vol. 103, Art. no. 102274, 2023, doi: 10.1016/j.lindif.2023.102274.',
    '[4] Microsoft, "Dictate your notes in OneNote," https://support.microsoft.com/en-us/onenote/dictate-your-notes-in-onenote, accessed Dec. 21, 2026.',
    '[5] Microsoft, "Transcribe your recordings," https://support.microsoft.com/en-us/word/transcribe-your-recordings, accessed Dec. 21, 2026. This page describes Word transcription and also lists OneNote among applicable products; it is not the same feature as OneNote Dictate.',
    '[6] Notion, "How to use Notion Notetaker," https://www.notion.com/help/how-to-use-notion-notetaker, accessed Dec. 21, 2026.',
    '[7] Otter.ai, "Transcribe all conversations," https://otter.ai/transcription, accessed Dec. 21, 2026.',
    '[8] Otter.ai, "Automated Slide Capture Overview," https://help.otter.ai/hc/en-us/articles/5093321813911-Automated-Slide-Capture-Overview, accessed Dec. 21, 2026.',
    '[9] Google, "Gemini Notebook," https://notebooklm.google/, accessed Dec. 21, 2026. The page states that NotebookLM is now Gemini Notebook as of July 2026 and that the two names refer to the same product. Source upload help: https://support.google.com/gemininotebook/answer/16215270, accessed Dec. 21, 2026.',
    '[10] H. Bu, J. Du, X. Na, B. Wu, and H. Zheng, "AISHELL-1: An open-source Mandarin speech corpus and a speech recognition baseline," in Proc. 20th Oriental COCOSDA, 2017, pp. 1-5, doi: 10.1109/ICSDA.2017.8384449.',
    '[11] Web Speech API Community Group, "Web Speech API," Draft Community Group Report, Oct. 27, 2026. https://webaudio.github.io/web-speech-api/, accessed Dec. 21, 2026.',
    '[12] B. Desplanques, J. Thienpondt, and K. Demuynck, "ECAPA-TDNN: Emphasized Channel Attention, Propagation and Aggregation in TDNN Based Speaker Verification," in Proc. Interspeech, 2020, pp. 3830-3834, doi: 10.21437/Interspeech.2020-2650.',
    '[13] H. Bredin, R. Yin, J. M. Coria, G. Gelly, P. Korshunov, and M. Lavechin, "pyannote.audio: Neural building blocks for speaker diarization," in Proc. IEEE ICASSP, 2020, pp. 7124-7128, doi: 10.1109/ICASSP40776.2020.9052974.',
    '[14] V. I. Levenshtein, "Binary codes capable of correcting deletions, insertions, and reversals," Soviet Physics Doklady, vol. 10, no. 8, pp. 707-710, 1966.',
    '[15] F. Wang, C.-W. Ngo, and T.-C. Pong, "Synchronization of lecture videos and electronic slides by video text analysis," in Proc. 11th ACM Int. Conf. Multimedia, 2003, pp. 315-318, doi: 10.1145/957013.957080.',
    '[16] P. Lewis et al., "Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks," in Advances in Neural Information Processing Systems, vol. 33, pp. 9459-9474, 2020.',
    '[17] Z. Ji et al., "Survey of Hallucination in Natural Language Generation," ACM Computing Surveys, vol. 55, no. 12, Art. no. 248, 2023, doi: 10.1145/3571730.',
    '[18] H. Rashkin et al., "Measuring Attribution in Natural Language Generation Models," Computational Linguistics, vol. 49, no. 4, pp. 777-840, 2023, doi: 10.1162/coli_a_00486.',
    '[19] T. Gao, H. Yen, J. Yu, and D. Chen, "Enabling Large Language Models to Generate Text with Citations," in Proc. EMNLP, 2023, pp. 6465-6488, doi: 10.18653/v1/2023.emnlp-main.398.',
    '[20] Flutter, "Flutter - Build apps for any screen," https://flutter.dev/, accessed Dec. 21, 2026.',
    '[21] Supabase, "Supabase Documentation," https://supabase.com/docs, accessed Dec. 21, 2026.',
    '[22] PostgreSQL Global Development Group, "Row Security Policies," https://www.postgresql.org/docs/current/ddl-rowsecurity.html, accessed Dec. 21, 2026.',
    '[23] n8n, "n8n Documentation," https://docs.n8n.io/, accessed Dec. 21, 2026.',
    '[24] Google, "Gemini API documentation," https://ai.google.dev/gemini-api/docs, accessed Dec. 21, 2026.'
  )
  $end = $doc.Content
  $end.Collapse(0) | Out-Null
  foreach ($r in $refs) {
    $end.InsertAfter($r + "`r")
    $end.Collapse(0) | Out-Null
  }
  Log 'REFERENCES WRITTEN'

  $doc.Save()
  Log ("SAVED PAGES={0} PARAS={1} TABLES={2} IMAGES={3}" -f $doc.ComputeStatistics(2), $doc.Paragraphs.Count, $doc.Tables.Count, $doc.InlineShapes.Count)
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
