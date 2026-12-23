$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Out = 'C:\intellect_archive_app\docs\thesis\batch5-build\figures'
New-Item -ItemType Directory -Force -Path $Out | Out-Null

function New-Canvas([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
  $g.Clear([System.Drawing.Color]::White)
  return @{ Bmp = $bmp; G = $g }
}
function Save-Canvas($c, [string]$name) {
  $path = Join-Path $Out $name
  $c.G.Dispose()
  $c.Bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $c.Bmp.Dispose()
  Write-Output $path
}
function Draw-Box($g, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text, [int]$size = 20) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(246, 246, 246))
  $g.FillRectangle($brush, $x, $y, $w, $h)
  $g.DrawRectangle($pen, $x, $y, $w, $h)
  $font = New-Object System.Drawing.Font 'Microsoft JhengHei', $size
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $rect = New-Object System.Drawing.RectangleF $x, $y, $w, $h
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $rect, $sf)
  $pen.Dispose(); $brush.Dispose(); $font.Dispose(); $sf.Dispose()
}
function Draw-Arrow($g, [int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::ArrowAnchor
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
  $pen.Dispose()
}
function Draw-Label($g, [string]$text, [int]$x, [int]$y, [int]$size = 18) {
  $font = New-Object System.Drawing.Font 'Microsoft JhengHei', $size
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $x, $y)
  $font.Dispose()
}
function Draw-Frame($g, [int]$x, [int]$y, [int]$w, [int]$h, [string]$title) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $g.DrawRectangle($pen, $x, $y, $w, $h)
  Draw-Label $g $title ($x + 12) ($y + 8) 20
  $pen.Dispose()
}

# Figure 3-1
$c = New-Canvas 1600 980
$g = $c.G
Draw-Frame $g 30 30 980 900 '本機範圍'
Draw-Frame $g 1060 30 500 900 '離開本機的服務'
Draw-Box $g 70 90 420 90 "Flutter Web`n筆記介面" 20
Draw-Box $g 540 90 420 90 "本機快取`n課程目錄與章節內容" 20
Draw-Arrow $g 490 135 540 135
Draw-Box $g 70 230 420 90 "麥克風擷取`n單聲道 PCM" 20
Draw-Box $g 540 230 420 90 "本機語音伺服器`nWhisper 分段辨識與聲紋" 20
Draw-Arrow $g 490 275 540 275
Draw-Box $g 540 360 420 80 "場次音訊寫入本機 WAV`n已接收音訊長於 2 秒" 18
Draw-Arrow $g 750 320 750 360
Draw-Box $g 70 480 890 90 "開始錄音時先嘗試本機 Whisper；啟動失敗才改用 Chrome 備援。錄音中失去連線時暫停，不在錄音中改切 Chrome。" 16
Draw-Box $g 70 610 420 90 "本機 n8n`n七條 AI 工作流" 20
Draw-Box $g 540 610 420 90 "Chrome 語音辨識備援`n取得文字後於前端分段" 18
Draw-Box $g 1100 120 420 100 "Supabase`n帳號、資料庫、私有圖片桶" 20
Draw-Box $g 1100 320 420 100 "Gemini 2.5 Flash`n排版、摘要、問答、影像與連結" 18
Draw-Box $g 1100 520 420 100 "目標網頁`n連結摘要時由工作流擷取" 18
Draw-Arrow $g 960 135 1100 170
Draw-Arrow $g 490 655 1100 370
Draw-Arrow $g 1310 420 1310 520
Draw-Label $g '本系統不是完全離線：帳號、同步與生成模型請求仍離開本機。' 70 900 18
Save-Canvas $c 'fig3-1-architecture.png'

# Figure 3-2. course_id is not drawn as a foreign key.
$c = New-Canvas 1600 900
$g = $c.G
Draw-Box $g 80 60 360 110 "auth.users`nPK id" 20
Draw-Box $g 620 60 420 130 "profiles`nPK id`nemail, display_name`n條件：auth.uid() = id" 18
Draw-Arrow $g 440 115 620 115
Draw-Label $g '外鍵，刪除帳號時一併刪除' 450 80 16
Draw-Box $g 80 280 520 180 "courses`nPK id`nuser_id 外鍵指向 auth.users`nname, semester, terminology, chapters`n條件：auth.uid() = user_id" 18
Draw-Arrow $g 260 170 260 280
Draw-Box $g 760 280 700 200 "chapter_contents`nPK id`nuser_id 外鍵指向 auth.users`ncourse_id 只保存課程識別字串`n不是指向 courses 的外鍵`ncontent, last_updated`n條件：auth.uid() = user_id" 18
Draw-Arrow $g 260 170 900 280
Draw-Box $g 80 560 1380 180 "chapter-images 私有儲存桶`n路徑第一層 = auth.uid()`n{使用者 ID}/{章節 ID}/{區塊 ID}_{檔名}`n此儲存桶不是資料表，也沒有資料表外鍵" 20
Draw-Label $g '實線箭頭只表示 schema.sql 中實際存在的外鍵。course_id 的對應是應用層識別，不是資料庫外鍵。' 80 780 18
Save-Canvas $c 'fig3-2-erd.png'

# Figure 3-3
$c = New-Canvas 1700 980
$g = $c.G
Draw-Box $g 40 40 520 250 "Chapter`nid, courseName`nsegments, blocks`nimages（舊式欄位）`ngeneratedOutput, generatedOutputTool`nlastUpdated" 18
Draw-Box $g 640 40 1000 280 "SpeechSegment`nid, content, status, createdAt`nsessionId, source, eventId, eventRevision`naudioStart, audioEnd, userEdited`nasrText：可由 JSON 讀入，現行 toJson 不寫出" 18
Draw-Box $g 640 360 1000 220 "NoteBlock`nid, type, content, extractedText`nstorageUrl, name, status, errorMessage`ncreatedAt, order`ninsertAfterSegmentCount（預設 -1）" 18
Draw-Arrow $g 560 120 640 120
Draw-Arrow $g 560 200 640 430
Draw-Box $g 40 360 520 180 "NoteImage（舊式）`nid, name, base64Data, createdAt`n本機快取可保存；雲端上傳目前寫入 blocks" 18
Draw-Box $g 40 640 1600 280 "持久化說明`n事件欄位與音訊起迄若有值，會隨 Chapter.toJson 寫入本機快取，並隨雲端 content JSON 保存。`nasrText 不會由現行 toJson 寫出。事件關閉紀錄只留在編輯器記憶體，重新載入後清除。`n雲端資料表沒有為這些欄位另建欄位，它們位於 chapter_contents.content。" 18
Save-Canvas $c 'fig3-3-datamodel.png'

# Figure 4-3 Whisper, formerly 4-9
$c = New-Canvas 1500 1280
$g = $c.G
Draw-Box $g 420 30 660 70 '開始錄音' 22
Draw-Box $g 420 140 660 80 '嘗試啟動本機 Whisper 場次' 20
Draw-Arrow $g 750 100 750 140
Draw-Box $g 80 280 520 90 "啟動失敗`n改用 Chrome 備援並提示" 20
Draw-Box $g 860 280 560 90 "啟動成功`n使用 Whisper 主路徑" 20
Draw-Arrow $g 560 180 340 280
Draw-Arrow $g 940 180 1140 280
Draw-Box $g 860 420 560 80 '擷取音訊並分段上傳' 20
Draw-Arrow $g 1140 370 1140 420
Draw-Box $g 860 540 560 80 '停頓或長度上限後定稿' 20
Draw-Arrow $g 1140 500 1140 540
Draw-Box $g 860 660 560 80 '專有名詞校正' 20
Draw-Arrow $g 1140 620 1140 660
Draw-Box $g 860 780 560 80 '若已鎖定，進行教師聲紋篩選' 20
Draw-Arrow $g 1140 740 1140 780
Draw-Box $g 860 900 560 90 "依事件識別寫入`n新增、忽略、更新或保留衝突" 18
Draw-Arrow $g 1140 860 1140 900
Draw-Box $g 860 1030 560 80 '停止時定稿剩餘音訊並結束場次' 18
Draw-Arrow $g 1140 990 1140 1030
Draw-Box $g 80 540 520 120 "錄音中輪詢失敗`n提示失去連線並暫停`n不在錄音中改切 Chrome" 18
Draw-Arrow $g 860 460 600 580
Draw-Label $g '備援只在開始錄音且 Whisper 無法啟動時選擇。' 80 1180 18
Save-Canvas $c 'fig4-3-whisper-flow.png'

# Figure 4-4 Chrome, formerly 4-10
$c = New-Canvas 1600 1100
$g = $c.G
Draw-Box $g 480 30 640 70 '瀏覽器回傳辨識文字' 20
Draw-Box $g 480 140 640 70 '剝除已提交前綴並更新暫存' 20
Draw-Arrow $g 800 100 800 140
Draw-Box $g 480 250 640 70 '停頓、長度上限或停止時提交' 20
Draw-Arrow $g 800 210 800 250
Draw-Box $g 480 360 640 70 '專有名詞校正' 20
Draw-Arrow $g 800 320 800 360
Draw-Box $g 480 470 640 80 '檢查場次、來源與事件識別' 20
Draw-Arrow $g 800 430 800 470
Draw-Box $g 40 640 360 120 "沒有確認事件識別`n已有完全相同文字則忽略`n否則新增或保留衝突" 16
Draw-Box $g 430 640 340 120 "相同事件且文字相同`n忽略重送" 18
Draw-Box $g 800 640 340 120 "可靠且較新版本`n更新原段落" 18
Draw-Box $g 1170 640 380 120 "沒有可靠更新證據`n兩段都保留" 18
Draw-Arrow $g 700 550 220 640
Draw-Arrow $g 760 550 600 640
Draw-Arrow $g 840 550 970 640
Draw-Arrow $g 900 550 1360 640
Draw-Label $g '文字相似、前後綴延伸與程式流水號，都不能單獨作為更新證據。' 40 820 18
Draw-Label $g '正式 Chrome 提交目前沒有可靠版本號。同一輪聽寫再次提交不同文字時，會另給新的事件識別。' 40 870 18
Draw-Label $g '相似度只用於暫存階段判斷是否仍屬同一句預覽，不用於直接刪除已寫入段落。' 40 920 18
Save-Canvas $c 'fig4-4-chrome-flow.png'

function Save-Stack([string[]]$paths, [string[]]$labels, [string]$name) {
  $images = @()
  foreach ($p in $paths) { $images += [System.Drawing.Image]::FromFile($p) }
  $width = 1500
  $labelH = 46
  $gap = 24
  $heights = @()
  $total = 20
  foreach ($img in $images) {
    $h = [int]($img.Height * ($width / $img.Width))
    $heights += $h
    $total += $labelH + $h + $gap
  }
  $bmp = New-Object System.Drawing.Bitmap $width, $total
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.Color]::White)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $font = New-Object System.Drawing.Font 'Microsoft JhengHei', 22
  $y = 10
  for ($i = 0; $i -lt $images.Count; $i++) {
    $g.DrawString($labels[$i], $font, [System.Drawing.Brushes]::Black, 8, $y)
    $y += $labelH
    $g.DrawImage($images[$i], 0, $y, $width, $heights[$i])
    $y += $heights[$i] + $gap
  }
  $font.Dispose(); $g.Dispose()
  $path = Join-Path $Out $name
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  foreach ($img in $images) { $img.Dispose() }
  Write-Output $path
}

Save-Stack @(
  'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-text-workflow.png',
  'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-process-image.png',
  'C:\intellect_archive_app\docs\thesis\figures\shot-n8n-process-link.png'
) @(
  '（a）文字類工作流實際節點，以可溯源問答為例',
  '（b）投影片 OCR 工作流實際節點',
  '（c）連結摘要工作流實際節點'
) 'fig3-5-n8n-workflows.png'

Save-Stack @(
  'C:\intellect_archive_app\docs\thesis\batch4-build\figures\shot-home.png',
  'C:\intellect_archive_app\docs\thesis\figures\ui-chapters.png'
) @(
  '（a）首頁與新增課程',
  '（b）課程詳情與章節列表'
) 'fig4-1-course-ui.png'

Save-Stack @(
  'C:\intellect_archive_app\docs\thesis\figures\shot-summary.png',
  'C:\intellect_archive_app\docs\thesis\figures\shot-review-quiz.png'
) @(
  '（a）課堂摘要',
  '（b）複習測驗與批改結果'
) 'fig4-11-after-class.png'
