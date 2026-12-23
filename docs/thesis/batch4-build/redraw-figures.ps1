$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Out = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures'
New-Item -ItemType Directory -Force $Out | Out-Null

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
}
function Draw-Box($g, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text, [int]$size = 18) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(246, 246, 246))
  $g.FillRectangle($brush, $x, $y, $w, $h)
  $g.DrawRectangle($pen, $x, $y, $w, $h)
  $font = New-Object System.Drawing.Font '標楷體', $size
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $rect = New-Object System.Drawing.RectangleF $x, $y, $w, $h
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $rect, $sf)
  $pen.Dispose(); $brush.Dispose(); $font.Dispose(); $sf.Dispose()
}
function Draw-Diamond($g, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text, [int]$size = 16) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $pts = @(
    (New-Object System.Drawing.Point ($x + [int]($w / 2)), $y),
    (New-Object System.Drawing.Point ($x + $w), ($y + [int]($h / 2))),
    (New-Object System.Drawing.Point ($x + [int]($w / 2)), ($y + $h)),
    (New-Object System.Drawing.Point $x, ($y + [int]($h / 2)))
  )
  $g.DrawPolygon($pen, $pts)
  $font = New-Object System.Drawing.Font '標楷體', $size
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $rect = New-Object System.Drawing.RectangleF ($x + 18), ($y + 8), ($w - 36), ($h - 16)
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $rect, $sf)
  $pen.Dispose(); $font.Dispose(); $sf.Dispose()
}
function Draw-Arrow($g, [int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
  $pen.Dispose()
  $dx = $x2 - $x1
  $dy = $y2 - $y1
  $len = [Math]::Sqrt(($dx * $dx) + ($dy * $dy))
  if ($len -lt 1) { return }
  $ux = $dx / $len
  $uy = $dy / $len
  $px = -$uy
  $py = $ux
  $size = 12
  $bx = $x2 - ($ux * $size)
  $by = $y2 - ($uy * $size)
  $pts = @(
    (New-Object System.Drawing.Point $x2, $y2),
    (New-Object System.Drawing.Point ([int]($bx + $px * 6)), ([int]($by + $py * 6))),
    (New-Object System.Drawing.Point ([int]($bx - $px * 6)), ([int]($by - $py * 6)))
  )
  $g.FillPolygon([System.Drawing.Brushes]::Black, $pts)
}
function Draw-Label($g, [string]$text, [int]$x, [int]$y, [int]$size = 16) {
  $font = New-Object System.Drawing.Font '標楷體', $size
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $x, $y)
  $font.Dispose()
}
function Crop-Image([string]$src, [string]$dst, [int]$pad, [int]$bgMin) {
  $bmp = [System.Drawing.Bitmap]::FromFile($src)
  $minX = $bmp.Width; $minY = $bmp.Height; $maxX = 0; $maxY = 0
  for ($y = 0; $y -lt $bmp.Height; $y += 2) {
    for ($x = 0; $x -lt $bmp.Width; $x += 2) {
      $c = $bmp.GetPixel($x, $y)
      $dark = ($c.R -lt $bgMin -or $c.G -lt $bgMin -or $c.B -lt $bgMin)
      $lightInk = ($bgMin -gt 200 -and ($c.R -lt 245 -or $c.G -lt 245 -or $c.B -lt 245))
      if (($bgMin -gt 200 -and $lightInk) -or ($bgMin -le 80 -and ($c.R -gt 28 -or $c.G -gt 28 -or $c.B -gt 28))) {
        if ($x -lt $minX) { $minX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  if ($maxX -le $minX) { $bmp.Dispose(); Copy-Item $src $dst -Force; return }
  $minX = [Math]::Max(0, $minX - $pad)
  $minY = [Math]::Max(0, $minY - $pad)
  $maxX = [Math]::Min($bmp.Width - 1, $maxX + $pad)
  $maxY = [Math]::Min($bmp.Height - 1, $maxY + $pad)
  $w = $maxX - $minX + 1
  $h = $maxY - $minY + 1
  $crop = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($crop)
  $g.DrawImage($bmp, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), (New-Object System.Drawing.Rectangle $minX, $minY, $w, $h), [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $bmp.Dispose()
  $crop.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
  $crop.Dispose()
}

# 圖3-1
$c = New-Canvas 1400 860
$g = $c.G
Draw-Label $g '本機範圍' 40 16 20
Draw-Label $g '外部服務' 980 16 20
$g.DrawRectangle((New-Object System.Drawing.Pen ([System.Drawing.Color]::Black), 2), 24, 52, 900, 760)
$g.DrawRectangle((New-Object System.Drawing.Pen ([System.Drawing.Color]::Black), 2), 960, 52, 410, 760)
Draw-Box $g 60 90 250 70 "Flutter Web`n筆記介面" 18
Draw-Box $g 380 90 280 70 "本機快取`n課程目錄與章節內容" 18
Draw-Arrow $g 310 125 380 125
Draw-Box $g 60 230 250 80 "麥克風擷取`nPCM 16 kHz" 18
Draw-Box $g 380 230 280 80 "本機語音伺服器`n分段辨識與聲紋" 18
Draw-Arrow $g 310 270 380 270
Draw-Box $g 380 340 280 70 "WAV 保存`n音訊長於 2 秒時寫入" 16
Draw-Arrow $g 520 310 520 340
Draw-Box $g 60 470 250 80 "本機 n8n`n七條 AI 工作流" 18
Draw-Box $g 60 620 600 90 "瀏覽器語音辨識備援`n由 speech_to_text 呼叫，取回文字後於前端分段" 16
Draw-Box $g 1000 120 330 90 "Supabase`nAuth、資料庫、私有圖片桶" 18
Draw-Box $g 1000 470 330 80 "Gemini 2.5 Flash" 18
Draw-Box $g 1000 600 330 80 "目標網頁" 18
Draw-Arrow $g 660 125 1000 155
Draw-Label $g '登入憑證' 760 96 14
Draw-Arrow $g 310 510 1000 510
Draw-Label $g '提示與請求' 620 480 14
Draw-Arrow $g 1000 640 310 510
Draw-Label $g '擷取網頁' 700 600 14
Draw-Label $g '資料路徑在前端與 Supabase 之間；AI 路徑經 n8n 呼叫 Gemini；語音辨識以本機 Whisper 為主。' 40 820 15
Save-Canvas $c 'fig3-1-architecture.png'

# 圖3-2
$c = New-Canvas 1280 720
$g = $c.G
Draw-Box $g 60 40 280 110 "auth.users`nPK id" 18
Draw-Box $g 520 40 340 110 "profiles`nPK id`nemail, display_name`n條件：auth.uid() = id" 16
Draw-Arrow $g 340 95 520 95
Draw-Label $g '1:1' 410 68 16
Draw-Box $g 60 280 360 180 "courses`nPK id`nuser_id`nname, semester, terminology, chapters`n條件：auth.uid() = user_id" 16
Draw-Box $g 560 280 420 180 "chapter_contents`nPK id`nuser_id, course_id`ncontent, last_updated`n條件：auth.uid() = user_id" 16
Draw-Arrow $g 200 150 200 280
Draw-Label $g '1:N' 210 200 16
Draw-Arrow $g 420 360 560 360
Draw-Label $g 'course_id' 450 328 14
Draw-Box $g 60 520 920 140 "chapter-images 私有儲存桶`n路徑第一層 = auth.uid()`n{使用者 ID}/{章節 ID}/{區塊 ID}_{檔名}" 18
Save-Canvas $c 'fig3-2-erd.png'

# 圖3-3
$c = New-Canvas 1280 700
$g = $c.G
Draw-Box $g 40 40 420 200 "Chapter`nid, courseName`nsegments, blocks`nimages（舊式欄位）`ngeneratedOutput, generatedOutputTool`nlastUpdated" 16
Draw-Box $g 620 40 600 120 "SpeechSegment`nid, content, status, createdAt" 18
Draw-Box $g 620 200 600 150 "NoteBlock`nid, type, content, extractedText`nstorageUrl, name, status, errorMessage`ncreatedAt, order`ninsertAfterSegmentCount 預設 -1" 16
Draw-Arrow $g 460 100 620 100
Draw-Arrow $g 460 180 620 250
Draw-Box $g 40 300 420 120 "NoteImage（舊式）`nid, name, base64Data, createdAt" 16
Draw-Box $g 40 470 1180 160 "區塊類型：text、image、link、audio、video`n目前筆記插入主要使用圖片與連結`n錨點表示插在已提交的第 N 段之後" 18
Save-Canvas $c 'fig3-3-datamodel.png'

# 圖3-4
$c = New-Canvas 1400 280
$g = $c.G
Draw-Box $g 30 80 220 100 "Webhook`n接收 POST" 18
Draw-Box $g 310 80 240 100 "程式節點`n檢查並組提示" 18
Draw-Box $g 610 80 220 100 "呼叫 Gemini" 18
Draw-Box $g 890 80 230 100 "整理固定欄位" 18
Draw-Box $g 1180 80 190 100 "Respond`n回傳 JSON" 18
Draw-Arrow $g 250 130 310 130
Draw-Arrow $g 550 130 610 130
Draw-Arrow $g 830 130 890 130
Draw-Arrow $g 1120 130 1180 130
Save-Canvas $c 'fig3-4-n8n-pipeline.png'

# 圖4-2
$c = New-Canvas 1200 780
$g = $c.G
Draw-Box $g 430 20 280 56 '開啟系統' 18
Draw-Arrow $g 570 76 570 110
Draw-Diamond $g 400 110 340 110 '已登入？' 18
Draw-Label $g '否' 300 145 16
Draw-Label $g '是' 760 145 16
Draw-Arrow $g 400 165 220 165
Draw-Arrow $g 740 165 900 165
Draw-Box $g 60 230 280 60 '顯示登入頁' 18
Draw-Arrow $g 200 165 200 230
Draw-Arrow $g 200 290 200 330
Draw-Box $g 40 330 320 70 "註冊、登入`n或忘記密碼重設" 16
Draw-Arrow $g 200 400 200 440
Draw-Box $g 40 440 320 70 "驗證碼開通`n並建立 profile" 16
Draw-Box $g 820 230 320 70 "進入首頁`n請求夾帶登入權杖" 16
Draw-Arrow $g 980 165 980 230
Draw-Arrow $g 980 300 980 340
Draw-Box $g 780 340 380 90 "其後可登出`n清除課程目錄與最近上課紀錄`n不刪除章節內容快取" 15
Draw-Arrow $g 360 475 820 265
Save-Canvas $c 'fig4-2-auth-flow.png'

# 圖4-9
$c = New-Canvas 1100 900
$g = $c.G
Draw-Label $g '本機 Whisper 主路徑' 36 16 22
$steps = @(
  '開始錄音，擷取麥克風音訊',
  '分段上傳至本機語音伺服器',
  'VAD 分段後以 Whisper 定稿',
  '專有名詞校正',
  '若已鎖定，進行教師聲紋篩選',
  '依事件識別寫入筆記',
  '停止時定稿剩餘音訊並結束場次'
)
$y = 64
foreach ($s in $steps) {
  Draw-Box $g 230 $y 640 68 $s 20
  if ($y -gt 64) { Draw-Arrow $g 550 ($y - 28) 550 $y }
  $y += 108
}
Draw-Label $g '寫入決策：新增、忽略、更新或保留衝突。文字相似不直接刪除段落。' 150 840 16
Save-Canvas $c 'fig4-9-whisper-flow.png'

# 圖4-10
$c = New-Canvas 1280 860
$g = $c.G
Draw-Label $g 'Chrome 備援路徑' 36 16 22
Draw-Box $g 340 60 600 60 '瀏覽器回傳辨識文字' 20
Draw-Arrow $g 640 120 640 152
Draw-Box $g 340 152 600 60 '剝除已提交前綴並更新暫存' 20
Draw-Arrow $g 640 212 640 244
Draw-Box $g 340 244 600 60 '停頓、長度上限或停止時提交' 20
Draw-Arrow $g 640 304 640 336
Draw-Box $g 340 336 600 60 '專有名詞校正' 20
Draw-Arrow $g 640 396 640 428
Draw-Box $g 300 428 680 64 '依場次、來源與事件識別判斷' 20
Draw-Arrow $g 640 492 640 530
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
$g.DrawLine($pen, 150, 530, 1130, 530)
$pen.Dispose()
Draw-Arrow $g 150 530 150 568
Draw-Arrow $g 430 530 430 568
Draw-Arrow $g 760 530 760 568
Draw-Arrow $g 1100 530 1100 568
Draw-Box $g 30 568 240 90 "無相同事件`n新增段落" 17
Draw-Box $g 310 568 240 90 "相同事件且文字相同`n忽略重送" 17
Draw-Box $g 640 568 250 90 "可靠且較新版本`n更新原段落" 17
Draw-Box $g 930 568 310 90 "無可靠更新證據`n兩段都保留" 17
Draw-Label $g '沒有確認事件識別時：筆記中已有完全相同文字則忽略，否則新增段落。' 40 690 16
Draw-Label $g '正式 Chrome 提交目前沒有可靠版本號。同一輪聽寫只有完全相同的重送才沿用原事件。' 40 730 16
Draw-Label $g '文字相似、前後綴延伸與程式流水號，都不能單獨作為更新證據。舊版近似重複即捨棄的規則已不再用於寫入筆記。' 40 770 16
Save-Canvas $c 'fig4-10-chrome-flow.png'

# 圖4-11
$c = New-Canvas 1200 1260
$g = $c.G
Draw-Label $g '鎖定流程' 36 12 20
Draw-Box $g 360 50 480 56 '使用者按「這是老師」' 18
Draw-Arrow $g 600 106 600 136
Draw-Box $g 360 136 480 56 '取按下前約 30 秒音訊' 18
Draw-Arrow $g 600 192 600 224
Draw-Diamond $g 360 224 480 110 "說話聲至少 8 秒`n且至少 4 個視窗？" 16
Draw-Label $g '否' 250 260 16
Draw-Arrow $g 360 279 200 279
Draw-Box $g 20 250 180 60 '鎖定失敗，句子直接寫入' 14
Draw-Label $g '是' 610 340 16
Draw-Arrow $g 600 334 600 370
Draw-Box $g 360 370 480 56 '最多兩輪 0.3 分位排除' 18
Draw-Arrow $g 600 426 600 456
Draw-Box $g 360 456 480 56 '計算中心向量與門檻' 18
Draw-Label $g '逐句篩選' 36 540 20
Draw-Diamond $g 360 580 480 100 '功能已啟用？' 18
Draw-Label $g '否' 250 612 16
Draw-Arrow $g 360 630 200 630
Draw-Box $g 20 600 180 60 '未啟用：直接寫入' 15
Draw-Label $g '是' 610 686 16
Draw-Arrow $g 600 680 600 712
Draw-Diamond $g 360 712 480 100 '已鎖定？' 18
Draw-Label $g '否' 250 744 16
Draw-Arrow $g 360 762 200 762
Draw-Box $g 20 732 180 60 '未鎖定：直接寫入' 15
Draw-Label $g '是' 610 818 16
Draw-Arrow $g 600 812 600 844
Draw-Diamond $g 340 844 520 100 '說話聲至少 0.8 秒？' 16
Draw-Label $g '否' 250 876 16
Draw-Arrow $g 340 894 200 894
Draw-Box $g 10 864 190 60 '語音過短：不確定並寫入' 14
Draw-Label $g '是' 610 950 16
Draw-Arrow $g 600 944 600 976
Draw-Box $g 360 976 480 56 '比對該句聲紋與中心向量' 16
Draw-Arrow $g 600 1032 600 1064
Draw-Diamond $g 340 1064 520 100 '比對是否成功？' 16
Draw-Label $g '否' 880 1096 16
Draw-Arrow $g 860 1114 980 1114
Draw-Box $g 980 1084 200 60 '比對失敗：寫入筆記' 14
Draw-Label $g '是' 610 1170 16
Draw-Label $g 's ≥ h：目標教師，寫入　　s < ℓ：其他人，列入過濾清單　　其餘：不確定，寫入' 70 1190 16
Save-Canvas $c 'fig4-11-voiceprint-flow.png'

# 圖4-13
$c = New-Canvas 1200 980
$g = $c.G
Draw-Box $g 400 20 360 56 '排版回傳文字' 18
Draw-Arrow $g 580 76 580 110
Draw-Diamond $g 360 110 440 100 '是否存在中間錨點？' 16
Draw-Label $g '否' 250 145 16
Draw-Label $g '是' 820 145 16
Draw-Arrow $g 580 210 580 244
Draw-Diamond $g 360 244 440 100 '標記數量與順序是否正確？' 16
Draw-Label $g '是' 820 280 16
Draw-Arrow $g 580 344 580 378
Draw-Diamond $g 360 378 440 100 '切分後是否仍有段落？' 16
Draw-Label $g '是' 820 414 16
Draw-Arrow $g 580 478 580 512
Draw-Box $g 380 512 400 70 "依標記切換`n並分配錨點與時間" 16
Draw-Arrow $g 360 160 180 160
Draw-Arrow $g 360 294 180 294
Draw-Arrow $g 360 428 180 428
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
$g.DrawLine($pen, 180, 160, 180, 620)
$pen.Dispose()
Draw-Arrow $g 180 620 180 650
Draw-Box $g 40 650 300 60 '字元比例備援' 18
Draw-Arrow $g 190 710 190 744
Draw-Box $g 20 744 340 70 "新段落為空則保留原文`n否則依字元比例重算錨點" 15
Draw-Arrow $g 190 814 190 848
Draw-Box $g 20 848 340 70 "新段落依舊段落`n字元比例分配時間" 15
Draw-Label $g '標記數量與順序正確，不表示標記仍在原語意位置。' 40 940 16
Save-Canvas $c 'fig4-13-anchor-remap.png'

# 圖4-14
$c = New-Canvas 1280 560
$g = $c.G
Draw-Label $g '備援方法：標記路徑不成立時使用' 30 16 18
Draw-Box $g 40 60 1200 70 '舊全文：各舊段落去除前後空白後串接。新全文：各新段落串接；新段落切分時已去除前後空白。' 16
Draw-Box $g 40 170 560 90 "L_old > 0 時 r = L_new / L_old`nL_old = 0 時 r = 1" 18
Draw-Box $g 680 170 560 90 'c_new = round(c_old × r)' 18
Draw-Box $g 40 300 1200 80 '新錨點取第一個累積長度大於或等於 c_new 的新段落之後；若無，則置於新段落末端。' 16
Draw-Box $g 40 420 1200 80 '例：舊全文 40 字、投影片位於第 20 字，排版後 36 字，則 r = 0.9，c_new = 18。' 16
Save-Canvas $c 'fig4-14-char-ratio.png'

# 圖4-16
$c = New-Canvas 1300 860
$g = $c.G
Draw-Box $g 40 20 180 50 '使用者' 18
Draw-Box $g 340 20 180 50 '前端' 18
Draw-Box $g 680 20 180 50 'n8n' 18
Draw-Box $g 1040 20 220 50 'Gemini 2.5 Flash' 16
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::Black), 2
$g.DrawLine($pen, 130, 70, 130, 780)
$g.DrawLine($pen, 430, 70, 430, 780)
$g.DrawLine($pen, 770, 70, 770, 780)
$g.DrawLine($pen, 1150, 70, 1150, 780)
$pen.Dispose()
Draw-Arrow $g 130 110 430 110
Draw-Label $g '1. 輸入問題' 180 82 15
Draw-Arrow $g 430 170 770 170
Draw-Label $g '2. 組成章節逐字稿與區塊文字' 450 142 15
Draw-Arrow $g 430 230 770 230
Draw-Label $g '3. 送出整章上下文與問題' 470 202 15
Draw-Arrow $g 770 290 1150 290
Draw-Label $g '4. 整段提示詞，溫度 0.35' 820 262 15
Draw-Arrow $g 1150 350 770 350
Draw-Label $g '5. 回答與出處資料' 860 322 15
Draw-Arrow $g 770 410 430 410
Draw-Label $g '6. 回傳 JSON' 520 382 15
Draw-Label $g '7. 解析來源並定位' 450 450 15
Draw-Arrow $g 430 520 130 520
Draw-Label $g '8. 顯示回答與可定位標籤' 160 492 15
Draw-Arrow $g 130 590 430 590
Draw-Label $g '9. 點擊出處標籤' 180 562 15
Draw-Arrow $g 430 660 130 660
Draw-Label $g '10. 跳轉並標示段落或投影片' 160 632 15
Draw-Label $g '此路徑沒有向量檢索。來源可定位，不代表引用內容支持回答。' 40 800 16
Save-Canvas $c 'fig4-16-qa-sequence.png'

# 圖4-21
$c = New-Canvas 1400 780
$g = $c.G
Draw-Label $g '開啟章節' 40 16 20
Draw-Label $g '上傳前檢查' 760 16 20
Draw-Box $g 40 60 560 56 '讀取本機與雲端版本' 18
Draw-Arrow $g 320 116 320 150
Draw-Diamond $g 70 150 500 110 '一方權重超過另一方加 50？' 16
Draw-Label $g '是' 70 270 16
Draw-Label $g '否' 540 270 16
Draw-Arrow $g 180 260 180 310
Draw-Arrow $g 460 260 460 310
Draw-Box $g 40 310 260 70 '選權重較大者' 18
Draw-Box $g 330 310 280 70 "選更新時間較新者`n時間相同則保留本機" 15
Draw-Box $g 760 60 580 56 '再讀取雲端版本' 18
Draw-Arrow $g 1050 116 1050 150
Draw-Diamond $g 820 150 460 110 '雲端讀取失敗？' 16
Draw-Label $g '是' 700 168 16
Draw-Box $g 600 175 200 64 "略過檢查`n並允許上傳" 15
Draw-Arrow $g 820 205 800 205
Draw-Label $g '否' 1220 270 16
Draw-Arrow $g 1050 260 1050 320
Draw-Diamond $g 800 320 500 120 "雲端時間仍等於基準，`n或未明顯較完整？" 15
Draw-Label $g '是' 760 450 16
Draw-Label $g '否' 1260 450 16
Draw-Arrow $g 920 440 920 490
Draw-Arrow $g 1180 440 1180 490
Draw-Box $g 800 490 240 60 '允許上傳' 18
Draw-Box $g 1080 490 260 60 '改採雲端版本' 18
Save-Canvas $c 'fig4-21-sync-flow.png'

# crop remaining source figures and screenshots
$media = 'C:\Users\cwps1\AppData\Local\Temp\v7-now-media\unz\word\media'
Crop-Image (Join-Path $media 'image13.png') (Join-Path $Out 'fig4-2-auth-flow-src.png') 24 250
Crop-Image (Join-Path $media 'image30.png') (Join-Path $Out 'fig4-19-quicknote-flow.png') 20 250
Crop-Image (Join-Path $media 'image9.png') (Join-Path $Out 'shot-n8n-text-workflow.png') 16 40
Crop-Image (Join-Path $media 'image10.png') (Join-Path $Out 'shot-n8n-process-image.png') 16 40
Crop-Image (Join-Path $media 'image11.png') (Join-Path $Out 'shot-n8n-process-link.png') 16 40
Crop-Image (Join-Path $media 'image12.png') (Join-Path $Out 'shot-login.png') 8 40
Crop-Image (Join-Path $media 'image14.png') (Join-Path $Out 'shot-home.png') 8 40
Crop-Image (Join-Path $media 'image19.png') (Join-Path $Out 'shot-editor.png') 8 40

Write-Output 'redrawn'
