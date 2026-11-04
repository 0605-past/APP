$ErrorActionPreference = 'Stop'
$OutRepo = 'C:\intellect_archive_app\docs\poster\poster_intellect_archive_v7.pptx'
$OutRepoZh = 'C:\intellect_archive_app\docs\poster\專題競賽海報_智慧課堂筆記_v7.pptx'
$OutDesktopZh = Join-Path $env:USERPROFILE 'OneDrive\Desktop\專題競賽海報_智慧課堂筆記_v7.pptx'
$Assets = 'C:\intellect_archive_app\docs\poster\assets'
function Pt([double]$mm) { return $mm / 25.4 * 72 }
function RGB([int]$r,[int]$g,[int]$b) { return $r + ($g*256) + ($b*65536) }
$W = Pt 841; $H = Pt 1189
$pp = New-Object -ComObject PowerPoint.Application
$pp.Visible = -1
$pres = $pp.Presentations.Add()
$pres.PageSetup.SlideWidth = $W
$pres.PageSetup.SlideHeight = $H
$s = $pres.Slides.Add(1, 12)
$navy = RGB 15 23 42; $navy2 = RGB 30 64 120; $teal = RGB 13 148 136; $amber = RGB 245 158 11
$paper = RGB 255 255 255; $text = RGB 20 20 20; $muted = RGB 55 65 81
$line = RGB 96 165 250; $yellow = RGB 255 214 102
function Shape($l,$t,$w,$h,$fill,$lineC) {
  $sh = $s.Shapes.AddShape(1, $l, $t, $w, $h)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = $fill
  if ($null -eq $lineC) { $sh.Line.Visible = 0 } else { $sh.Line.ForeColor.RGB = $lineC; $sh.Line.Weight = 3 }
  return $sh
}
function Txt($l,$t,$w,$h,$str,$sz,$bold,$col,$align) {
  $tb = $s.Shapes.AddTextbox(1, $l, $t, $w, $h)
  $tb.TextFrame.WordWrap = -1
  $tr = $tb.TextFrame.TextRange
  $tr.Text = [string]$str
  $tr.Font.Name = 'Microsoft JhengHei'; $tr.Font.NameFarEast = 'Microsoft JhengHei'
  $tr.Font.Size = $sz
  $tr.Font.Bold = $(if($bold){-1}else{0})
  $tr.Font.Color.RGB = $col
  $tr.ParagraphFormat.Alignment = $align
  $tr.ParagraphFormat.SpaceWithin = 1.12
  $tr.ParagraphFormat.SpaceAfter = 6
  $tb.TextFrame.MarginLeft = 12; $tb.TextFrame.MarginRight = 12
  $tb.TextFrame.MarginTop = 4; $tb.TextFrame.MarginBottom = 4
  return $tb
}
function Head($l,$t,$w,$title,$accent) {
  [void](Shape $l $t $w (Pt 22) $accent $null)
  [void](Txt ($l+(Pt 6)) ($t+(Pt 1)) ($w-(Pt 12)) (Pt 20) $title 44 $true (RGB 255 255 255) 1)
}

[void](Shape 0 0 $W $H $paper $null)

# HEADER ~100mm
[void](Shape 0 0 $W (Pt 100) $yellow $null)
[void](Txt (Pt 24) (Pt 6) (Pt 790) (Pt 22) "2026 澎湖縣大專校院暨高中職學生專題製作競賽" 44 $true $navy 2)
[void](Txt (Pt 24) (Pt 30) (Pt 790) (Pt 34) "智慧課堂筆記" 72 $true $navy2 2)
[void](Txt (Pt 24) (Pt 64) (Pt 790) (Pt 18) "即時多模態課堂筆記與可溯源 AI 問答系統（Intellect Archive）" 34 $true $text 2)
[void](Txt (Pt 24) (Pt 82) (Pt 790) (Pt 16) "指導老師：黃天祥　　組員：吳冠霆　　國立澎湖科技大學 資訊工程系　　大學組／電資與數位媒體群" 26 $false $muted 2)

# ABSTRACT ~195mm — large font fills box
$y = Pt 112
[void](Shape (Pt 20) $y (Pt 801) (Pt 195) $paper $line)
Head (Pt 20) $y (Pt 801) "摘要" $navy2
$abs = "大學生修課時，學生需同時處理教師口述與投影片資訊。傳統筆記偏重課後整理；現有知識庫工具多針對已上傳文件問答，較難支援上課當下邊聽邊記，並將投影片錨定於對應語音位置。" + "`r`n`r`n" + "本研究開發「智慧課堂筆記（Intellect Archive）」：以前端 Flutter Web 提供課程／章節管理、即時語音逐字稿與投影片時間軸錨點；以後端 n8n Webhook 串接 Google Gemini，完成自動排版、課堂摘要、投影片 OCR、可溯源 AI 問答與複習測驗；並以 Supabase 負責帳號登入與課程／章節／圖檔雲端隔離儲存，本機快取僅作加速。" + "`r`n`r`n" + "系統強調課中多模態同步與問答出處可回溯。目前核心功能已整合並可現場示範，預期效益為提升筆記整理效率與複習品質。"
[void](Txt (Pt 32) ($y+(Pt 28)) (Pt 776) (Pt 160) $abs 36 $false $text 1)

# MOTIVE | PURPOSE ~155mm
$y = Pt 320; $colW = Pt 392
[void](Shape (Pt 20) $y $colW (Pt 155) $paper $line)
Head (Pt 20) $y $colW "研究動機" $teal
$motive = "• 課中需同時接收口述與投影片，傳統工具偏重課後整理`r`n• 文件型知識庫難滿足「當下邊聽邊記」與投影片對齊語音`r`n• 瀏覽器 STT 常有錯字／贅詞，需 AI 校正與結構化`r`n• 課後問答若無出處，難以驗證是否對應課堂內容`r`n• 與 NotebookLM 等差異：聚焦修課現場時間軸"
[void](Txt (Pt 32) ($y+(Pt 28)) ($colW-(Pt 24)) (Pt 120) $motive 30 $false $text 1)
$x2 = (Pt 20)+$colW+(Pt 17)
[void](Shape $x2 $y $colW (Pt 155) $paper $line)
Head $x2 $y $colW "研究目的" $navy2
$purpose = "1. 即時語音逐字稿；錄音中插圖並保留時間軸錨點`r`n2. 以「課程 → 章節」管理學期，可設專有名詞`r`n3. 組裝逐字稿＋隱藏 OCR／連結摘要作 AI 上下文`r`n4. 問答附出處（語音段／投影片）並可跳轉`r`n5. n8n 串接 Gemini；Supabase 雲端、本機快取"
[void](Txt ($x2+(Pt 12)) ($y+(Pt 28)) ($colW-(Pt 24)) (Pt 120) $purpose 30 $false $text 1)

# ARCH ~130mm
$y = Pt 488
[void](Shape (Pt 20) $y (Pt 801) (Pt 130) $paper $line)
Head (Pt 20) $y (Pt 801) "系統架構" $navy
$boxes = @(
  @{t='Flutter Web'; s="課程／章節`r`n即時 STT`r`n投影片錨點"; c=$navy2},
  @{t='Supabase'; s="帳號登入`r`n課程／章節`r`n圖檔 Storage"; c=$teal},
  @{t='n8n 僅 AI'; s="排版／摘要`r`nOCR／問答`r`n複習測驗"; c=(RGB 194 65 12)},
  @{t='Gemini'; s="校正生成`r`n多模態理解`r`n結構化出處"; c=(RGB 91 33 182)}
)
$bw = Pt 170; $bh = Pt 82; $bx0 = Pt 45; $by = $y+(Pt 34)
for ($i=0; $i -lt 4; $i++) {
  $bx = $bx0 + $i*($bw+(Pt 28))
  [void](Shape $bx $by $bw $bh $boxes[$i].c $null)
  [void](Txt $bx ($by+(Pt 4)) $bw (Pt 24) $boxes[$i].t 30 $true (RGB 255 255 255) 2)
  [void](Txt $bx ($by+(Pt 30)) $bw (Pt 48) $boxes[$i].s 22 $false (RGB 241 245 249) 2)
  if ($i -lt 3) { [void](Txt ($bx+$bw+(Pt 1)) ($by+(Pt 24)) (Pt 26) (Pt 30) "→" 40 $true $teal 2) }
}

# RESULTS ~145mm
$y = Pt 632
[void](Shape (Pt 20) $y (Pt 801) (Pt 145) $paper $line)
Head (Pt 20) $y (Pt 801) "研究結果" $teal
$res = "已完成可運行 Flutter Web 與 AI 工作流，可現場連續示範：建立課程與章節 → 開始錄音並插入投影片（觸發 OCR）→ 自動排版或產生摘要 → 針對筆記提問並檢視出處跳轉 → 進行複習測驗。上述流程可於同一章節完成，顯示前端、工作流與 AI 已實際整合。" + "`r`n`r`n" + "三項優勢：(1) 課中語音與投影片時間軸同步；(2) 隱藏 OCR 組裝上下文並標註出處；(3) n8n 可觀測／可替換，Supabase RLS 隔離帳號。尚未大規模使用者實驗，故不以學習成效量化作結論，而以可展示之系統整合為成果主張。"
[void](Txt (Pt 32) ($y+(Pt 28)) (Pt 776) (Pt 110) $res 32 $false $text 1)

# UI — largest block ~300mm, BIG images filling width/height
$y = Pt 790
[void](Shape (Pt 20) $y (Pt 801) (Pt 300) $paper $line)
Head (Pt 20) $y (Pt 801) "介面展示" $navy2
$shots = @(@{f='ui-home.png';cap='① 課程首頁'},@{f='ui-chapters.png';cap='② 章節列表'},@{f='ui-editor.png';cap='③ 三欄編輯器'},@{f='ui-login.png';cap='④ 帳號登入'})
# 4 images: usable ~780 x 250 inside card
$iw = Pt 186; $ih = Pt 240
$iy = $y + (Pt 30)
$ix0 = Pt 32
for ($i=0; $i -lt 4; $i++) {
  $ix = $ix0 + $i*($iw+(Pt 10))
  [void](Shape ($ix-(Pt 2)) ($iy-(Pt 2)) ($iw+(Pt 4)) ($ih+(Pt 4)) (RGB 226 232 240) $null)
  $path = Join-Path $Assets $shots[$i].f
  if (Test-Path $path) { [void]$s.Shapes.AddPicture($path, 0, -1, $ix, $iy, $iw, $ih) }
  # caption overlay bar at bottom of image
  [void](Shape $ix ($iy+$ih-(Pt 28)) $iw (Pt 28) $navy $null)
  [void](Txt $ix ($iy+$ih-(Pt 26)) $iw (Pt 24) $shots[$i].cap 28 $true (RGB 255 255 255) 2)
}

# CONCLUSION ~70mm
$y = Pt 1105
[void](Shape (Pt 20) $y (Pt 801) (Pt 68) $navy $null)
[void](Txt (Pt 36) ($y+(Pt 4)) (Pt 140) (Pt 20) "結論" 36 $true $amber 1)
$con = "本系統已達可展示之課中多模態筆記原型，技術路徑與實作一致，符合電資實務專題「做得出、說得清」之目標。後續可朝向量檢索、更完整評測與介面優化擴充。"
[void](Txt (Pt 36) ($y+(Pt 28)) (Pt 770) (Pt 36) $con 30 $false (RGB 255 255 255) 1)

if (Test-Path $OutRepo) { Remove-Item $OutRepo -Force }
$pres.SaveAs($OutRepo)
$pres.Close(); $pp.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($pp) | Out-Null
[GC]::Collect()
Copy-Item $OutRepo $OutRepoZh -Force
Copy-Item $OutRepo $OutDesktopZh -Force
Write-Output "OK $OutDesktopZh"