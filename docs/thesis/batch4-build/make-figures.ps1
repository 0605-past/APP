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
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(40, 40, 40)), 2
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(245, 245, 245))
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

function Draw-Arrow($g, [int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(40, 40, 40)), 2
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::ArrowAnchor
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
  $pen.Dispose()
}

function Draw-Label($g, [string]$text, [int]$x, [int]$y, [int]$size = 16) {
  $font = New-Object System.Drawing.Font '標楷體', $size
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $x, $y)
  $font.Dispose()
}

# 圖4-9
$c = New-Canvas 1100 980
$g = $c.G
Draw-Label $g '本機 Whisper 主路徑' 40 20 22
$steps = @(
  '開始錄音，擷取麥克風音訊',
  '分段上傳至本機語音伺服器',
  'VAD 分段後以 Whisper 定稿',
  '專有名詞校正',
  '若已鎖定，進行教師聲紋篩選',
  '依事件識別寫入筆記',
  '停止時定稿剩餘音訊並結束場次'
)
$y = 70
foreach ($s in $steps) {
  Draw-Box $g 250 $y 600 70 $s 20
  if ($y -gt 70) { Draw-Arrow $g 550 ($y - 28) 550 $y }
  $y += 120
}
Draw-Label $g '寫入決策：新增、忽略、更新或保留衝突。文字相似不直接刪除段落。' 180 920 16
Save-Canvas $c 'fig4-9-whisper-flow.png'

# 圖4-10
$c = New-Canvas 1200 1100
$g = $c.G
Draw-Label $g 'Chrome 備援路徑' 40 20 22
Draw-Box $g 300 70 600 64 '瀏覽器回傳辨識文字' 20
Draw-Arrow $g 600 134 600 170
Draw-Box $g 300 170 600 64 '剝除已提交前綴並更新暫存' 20
Draw-Arrow $g 600 234 600 270
Draw-Box $g 300 270 600 64 '停頓、長度上限或停止時提交' 20
Draw-Arrow $g 600 334 600 370
Draw-Box $g 300 370 600 64 '專有名詞校正' 20
Draw-Arrow $g 600 434 600 470
Draw-Box $g 300 470 600 70 '依場次、來源與事件識別判斷' 20
Draw-Arrow $g 600 540 600 580
Draw-Box $g 40 580 260 90 "無相同事件`n新增段落" 18
Draw-Box $g 320 580 260 90 "相同事件且文字相同`n忽略重送" 18
Draw-Box $g 600 580 260 90 "可靠且較新版本`n更新原段落" 18
Draw-Box $g 880 580 280 90 "無可靠更新證據`n兩段都保留" 18
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(40, 40, 40)), 2
$g.DrawLine($pen, 170, 540, 1020, 540)
$pen.Dispose()
Draw-Arrow $g 170 540 170 580
Draw-Arrow $g 450 540 450 580
Draw-Arrow $g 730 540 730 580
Draw-Arrow $g 1020 540 1020 580
Draw-Label $g '正式 Chrome 提交目前沒有可靠版本號。同一輪聽寫只有完全相同的重送才沿用原事件。' 80 720 16
Draw-Label $g '文字相似、前後綴延伸與程式流水號，都不能單獨作為更新證據。' 80 760 16
Draw-Label $g '舊版近似重複即捨棄的規則已不再用於寫入筆記。' 80 800 16
Save-Canvas $c 'fig4-10-chrome-flow.png'

function Draw-Bars($name, $title, $labels, $series, $ymax, $ylabel) {
  $c = New-Canvas 1200 720
  $g = $c.G
  Draw-Label $g $title 40 20 22
  $left = 120; $bottom = 600; $top = 90; $width = 980; $height = 510
  $axis = New-Object System.Drawing.Pen ([System.Drawing.Color]::Black), 2
  $g.DrawLine($axis, $left, $top, $left, $bottom)
  $g.DrawLine($axis, $left, $bottom, ($left + $width), $bottom)
  $font = New-Object System.Drawing.Font 'Times New Roman', 14
  for ($i = 0; $i -le 5; $i++) {
    $val = $ymax * $i / 5
    $yy = $bottom - [int]($height * $i / 5)
    $g.DrawLine($axis, $left - 6, $yy, $left, $yy)
    $g.DrawString(('{0:0}' -f $val), $font, [System.Drawing.Brushes]::Black, 60, ($yy - 10))
  }
  Draw-Label $g $ylabel 20 50 14
  $colors = @(
    [System.Drawing.Color]::FromArgb(50, 50, 50),
    [System.Drawing.Color]::FromArgb(120, 120, 120),
    [System.Drawing.Color]::FromArgb(180, 180, 180)
  )
  $groupW = [int]($width / $labels.Count)
  $barW = [int](($groupW - 30) / $series.Count)
  for ($i = 0; $i -lt $labels.Count; $i++) {
    for ($s = 0; $s -lt $series.Count; $s++) {
      $v = [double]$series[$s].Values[$i]
      $bh = [int]($height * $v / $ymax)
      $x = $left + 16 + $i * $groupW + $s * $barW
      $brush = New-Object System.Drawing.SolidBrush $colors[$s]
      $g.FillRectangle($brush, $x, ($bottom - $bh), ($barW - 8), $bh)
      $brush.Dispose()
      $label = if ($v -eq [math]::Round($v)) { '{0:0}' -f $v } else { '{0:0.00}' -f $v }
      $g.DrawString($label, $font, [System.Drawing.Brushes]::Black, $x, ($bottom - $bh - 22))
    }
    $lf = New-Object System.Drawing.Font '標楷體', 16
    $g.DrawString($labels[$i], $lf, [System.Drawing.Brushes]::Black, ($left + 10 + $i * $groupW), ($bottom + 12))
    $lf.Dispose()
  }
  $lx = 700
  for ($s = 0; $s -lt $series.Count; $s++) {
    $brush = New-Object System.Drawing.SolidBrush $colors[$s]
    $g.FillRectangle($brush, $lx, 28, 22, 16)
    $brush.Dispose()
    Draw-Label $g $series[$s].Name ($lx + 28) 24 14
    $lx += 150
  }
  $axis.Dispose(); $font.Dispose()
  Save-Canvas $c $name
}

Draw-Bars 'chart-cer.png' '正式語音實驗之加權字元錯誤率' @('Whisper', 'Chrome') @(
  @{ Name = '基本 CER'; Values = @(10.56, 51.17) },
  @{ Name = 'OpenCC CER'; Values = @(8.49, 51.40) }
) 60 '單位：%'

Draw-Bars 'chart-whisper-subject.png' 'Whisper 主路徑各學科加權字元錯誤率' @('作業系統', '會計', '計算機網路') @(
  @{ Name = 'OpenCC CER'; Values = @(7.09, 11.20, 7.83) }
) 16 '單位：%'

Draw-Bars 'chart-ten-cases.png' '同一 10 案之寫入結果' @('修改前', '修改後') @(
  @{ Name = '通過案數'; Values = @(5, 10) }
) 12 '單位：案'

Draw-Bars 'chart-anchor.png' '錨點備援方法之完全正確率' @('無贅詞', '贅詞20%', '贅詞40%', '前半集中') @(
  @{ Name = '不重映射'; Values = @(7.7, 9.9, 7.7, 6.8) },
  @{ Name = '段數比例'; Values = @(49.7, 46.4, 48.5, 46.5) },
  @{ Name = '字元比例'; Values = @(94.8, 85.1, 86.7, 65.9) }
) 100 '單位：%'

Write-Output 'figures written'
