$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Out = 'C:\intellect_archive_app\docs\thesis\batch5-build\figures'

function New-Canvas([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
  $g.Clear([System.Drawing.Color]::White)
  return @{ Bmp = $bmp; G = $g }
}
function Save-Canvas($c, [string]$name) {
  $c.G.Dispose()
  $c.Bmp.Save((Join-Path $Out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $c.Bmp.Dispose()
}
function Draw-Box($g, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text, [int]$size = 18) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(246, 246, 246))
  $g.FillRectangle($brush, $x, $y, $w, $h)
  $g.DrawRectangle($pen, $x, $y, $w, $h)
  $font = New-Object System.Drawing.Font 'Microsoft JhengHei', $size
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, (New-Object System.Drawing.RectangleF $x, $y, $w, $h), $sf)
  $pen.Dispose(); $brush.Dispose(); $font.Dispose(); $sf.Dispose()
}
function Draw-Arrow($g, [int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::ArrowAnchor
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
  $pen.Dispose()
}
function Draw-Label($g, [string]$text, [int]$x, [int]$y, [int]$size = 16) {
  $font = New-Object System.Drawing.Font 'Microsoft JhengHei', $size
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $x, $y)
  $font.Dispose()
}

$c = New-Canvas 1700 1040
$g = $c.G
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30, 30, 30)), 2
$g.DrawRectangle($pen, 30, 30, 1040, 960)
$g.DrawRectangle($pen, 1120, 30, 540, 960)
$pen.Dispose()
Draw-Label $g '本機範圍' 48 42 20
Draw-Label $g '離開本機的服務' 1138 42 20
Draw-Box $g 60 90 460 80 "Flutter Web 筆記介面" 20
Draw-Box $g 580 90 450 80 "本機快取`n課程目錄與章節內容" 18
Draw-Arrow $g 520 130 580 130
Draw-Box $g 60 220 460 80 "麥克風擷取單聲道音訊" 20
Draw-Box $g 580 220 450 80 "本機語音伺服器`nWhisper 分段辨識與聲紋" 18
Draw-Arrow $g 520 260 580 260
Draw-Box $g 580 340 450 80 "場次音訊寫入本機 WAV`n已接收音訊長於 2 秒" 18
Draw-Arrow $g 805 300 805 340
Draw-Box $g 60 470 970 100 "開始錄音時先嘗試本機 Whisper。只有啟動失敗才改用 Chrome 備援。錄音中失去連線時暫停，不改切 Chrome。" 16
Draw-Box $g 60 620 460 90 "本機 n8n`n七條 AI 工作流" 20
Draw-Box $g 580 620 450 90 "Chrome 語音辨識備援`n取得文字後於前端分段" 18
Draw-Box $g 1160 120 460 100 "Supabase`n帳號、資料庫、私有圖片桶" 18
Draw-Box $g 1160 470 460 100 "Gemini 2.5 Flash`n排版、摘要、問答、影像與連結" 18
Draw-Box $g 1160 640 460 90 "目標網頁`n連結摘要時由工作流擷取" 18
Draw-Arrow $g 1030 130 1160 160
Draw-Arrow $g 290 710 290 780
Draw-Arrow $g 290 780 1160 780
Draw-Arrow $g 1160 780 1160 570
Draw-Arrow $g 1390 570 1390 640
Draw-Label $g '向右箭頭表示資料離開本機。本系統不是完全離線。' 60 940 18
Save-Canvas $c 'fig3-1-architecture.png'

$c = New-Canvas 1700 980
$g = $c.G
Draw-Box $g 60 50 340 100 "auth.users`nPK id" 20
Draw-Box $g 560 50 480 120 "profiles`nPK id`nemail, display_name`n條件：auth.uid() = id" 18
Draw-Arrow $g 400 100 560 100
Draw-Label $g '外鍵' 450 70 16
Draw-Box $g 60 280 620 200 "courses`nPK id`nuser_id 外鍵指向 auth.users`nname, semester, terminology, chapters`n條件：auth.uid() = user_id" 18
Draw-Arrow $g 230 150 230 280
Draw-Box $g 820 280 800 220 "chapter_contents`nPK id`nuser_id 外鍵指向 auth.users`ncourse_id 只保存課程識別字串`n不是指向 courses 的外鍵`ncontent, last_updated`n條件：auth.uid() = user_id" 18
Draw-Arrow $g 230 150 230 220
Draw-Arrow $g 230 220 1000 220
Draw-Arrow $g 1000 220 1000 280
Draw-Box $g 60 580 1560 180 "chapter-images 私有儲存桶`n路徑第一層 = auth.uid()`n{使用者 ID}/{章節 ID}/{區塊 ID}_{檔名}`n此儲存桶不是資料表，也沒有資料表外鍵" 20
Draw-Label $g '箭頭只表示 schema.sql 中實際存在的外鍵。course_id 的對應是應用層識別，不是資料庫外鍵。' 60 800 18
Save-Canvas $c 'fig3-2-erd.png'

function Crop-Top([string]$src, [int]$height) {
  $img = [System.Drawing.Bitmap]::FromFile($src)
  $h = [Math]::Min($height, $img.Height)
  $rect = New-Object System.Drawing.Rectangle 0, 0, $img.Width, $h
  $crop = $img.Clone($rect, $img.PixelFormat)
  $img.Dispose()
  return $crop
}
function Save-StackImages($images, [string[]]$labels, [string]$name) {
  $width = 1500
  $labelH = 42
  $gap = 16
  $heights = @()
  $total = 16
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
  $y = 8
  for ($i = 0; $i -lt $images.Count; $i++) {
    $g.DrawString($labels[$i], $font, [System.Drawing.Brushes]::Black, 8, $y)
    $y += $labelH
    $g.DrawImage($images[$i], 0, $y, $width, $heights[$i])
    $y += $heights[$i] + $gap
  }
  $font.Dispose(); $g.Dispose()
  $bmp.Save((Join-Path $Out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  foreach ($img in $images) { $img.Dispose() }
}

$summary = [System.Drawing.Image]::FromFile('C:\intellect_archive_app\docs\thesis\figures\shot-summary.png')
$quiz = Crop-Top 'C:\intellect_archive_app\docs\thesis\figures\shot-review-quiz.png' 760
Save-StackImages @($summary, $quiz) @('（a）課堂摘要', '（b）複習測驗與批改結果') 'fig4-11-after-class.png'

Add-Type -AssemblyName System.Drawing
Get-ChildItem (Join-Path $Out '*.png') | ForEach-Object {
  $img = [System.Drawing.Image]::FromFile($_.FullName)
  '{0} {1}x{2}' -f $_.Name, $img.Width, $img.Height
  $img.Dispose()
}
