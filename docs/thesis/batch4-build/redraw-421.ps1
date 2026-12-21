$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Out = 'C:\intellect_archive_app\docs\thesis\batch4-build\figures\fig4-21-sync-flow-v2.png'
$bmp = New-Object System.Drawing.Bitmap 1800, 1280
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$g.Clear([System.Drawing.Color]::White)
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30,30,30)), 3
$fill = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(245,245,245))
$font = New-Object System.Drawing.Font '標楷體', 24
$title = New-Object System.Drawing.Font '標楷體', 30
$sf = New-Object System.Drawing.StringFormat
$sf.Alignment = [System.Drawing.StringAlignment]::Center
$sf.LineAlignment = [System.Drawing.StringAlignment]::Center

function Box([int]$x,[int]$y,[int]$w,[int]$h,[string]$text) {
  $g.FillRectangle($fill, $x, $y, $w, $h)
  $g.DrawRectangle($pen, $x, $y, $w, $h)
  $rect = New-Object System.Drawing.RectangleF ($x+10), ($y+8), ($w-20), ($h-16)
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $rect, $sf)
}
function Diamond([int]$cx,[int]$cy,[int]$w,[int]$h,[string]$text) {
  $pts = @(
    (New-Object System.Drawing.Point $cx, ($cy - [int]($h/2))),
    (New-Object System.Drawing.Point ($cx + [int]($w/2)), $cy),
    (New-Object System.Drawing.Point $cx, ($cy + [int]($h/2))),
    (New-Object System.Drawing.Point ($cx - [int]($w/2)), $cy)
  )
  $g.FillPolygon($fill, $pts)
  $g.DrawPolygon($pen, $pts)
  $rect = New-Object System.Drawing.RectangleF ($cx - 190), ($cy - 52), 380, 104
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $rect, $sf)
}
function Arrow([int]$x1,[int]$y1,[int]$x2,[int]$y2) {
  $p = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(30,30,30)), 3
  $p.EndCap = [System.Drawing.Drawing2D.LineCap]::ArrowAnchor
  $g.DrawLine($p, $x1, $y1, $x2, $y2)
  $p.Dispose()
}
function Label([string]$text,[int]$x,[int]$y) {
  $g.DrawString($text, $font, [System.Drawing.Brushes]::Black, $x, $y)
}

$g.DrawString('開啟章節', $title, [System.Drawing.Brushes]::Black, 70, 20)
$g.DrawString('上傳前檢查', $title, [System.Drawing.Brushes]::Black, 1040, 20)

Box 120 80 620 78 '讀取本機與雲端版本'
Arrow 430 158 430 210
Diamond 430 320 620 210 "一方權重超過另一方加 50？"
Arrow 430 425 430 470
$g.DrawLine($pen, 180, 470, 680, 470)
Arrow 180 470 180 530
Arrow 680 470 680 530
Label '是' 140 478
Label '否' 640 478
Box 40 540 280 96 '選權重較大者'
Box 500 540 400 96 "還更新時間較新者`n時間相同則保留本機"

Box 820 275 250 100 "略過檢查`n並允許上傳"
Arrow 740 320 820 320

Box 1160 80 520 78 '再讀取雲端版本'
Arrow 1420 158 1420 210
Diamond 1420 320 500 190 '雲端讀取失敗？'
Arrow 1170 320 1070 320
Label '是' 1088 278
Arrow 1420 415 1420 500
Label '否' 1440 430
Diamond 1420 640 700 250 "雲端時間仍等於基準，`n或未明顯較完整？"
Arrow 1420 765 1420 810
$g.DrawLine($pen, 1180, 810, 1660, 810)
Arrow 1180 810 1180 870
Arrow 1660 810 1660 870
Label '是' 1140 818
Label '否' 1620 818
Box 1040 880 280 96 '允許上傳'
Box 1540 880 240 96 '改採雲端版本'

$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$pen.Dispose(); $fill.Dispose(); $font.Dispose(); $title.Dispose(); $sf.Dispose()
Write-Output "WROTE $Out"
