$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-batch4-inspect.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("PAGES=$($doc.ComputeStatistics(2))")
[void]$sb.AppendLine("PARAS=$($doc.Paragraphs.Count)")
[void]$sb.AppendLine("TABLES=$($doc.Tables.Count)")
[void]$sb.AppendLine("IMAGES=$($doc.InlineShapes.Count)")
[void]$sb.AppendLine("TOCS=$($doc.TablesOfContents.Count)")
[void]$sb.AppendLine("TOFS=$($doc.TablesOfFigures.Count)")
$ps = $doc.PageSetup
[void]$sb.AppendLine(("MARGINS L={0:N2} R={1:N2} T={2:N2} B={3:N2} FOOTER={4:N2} PAGEW={5:N2} PAGEH={6:N2}" -f $ps.LeftMargin, $ps.RightMargin, $ps.TopMargin, $ps.BottomMargin, $ps.FooterDistance, $ps.PageWidth, $ps.PageHeight))
[void]$sb.AppendLine('---STYLES SAMPLE---')
$seen = @{}
foreach ($p in $doc.Paragraphs) {
  $st = $p.Style.NameLocal
  if (-not $seen.ContainsKey($st)) {
    $seen[$st] = 1
    $f = $p.Range.Font
    [void]$sb.AppendLine(("STYLE {0} FE={1} EN={2} SIZE={3} BOLD={4} LSRule={5} LS={6}" -f $st, $f.NameFarEast, $f.Name, $f.Size, $f.Bold, $p.Format.LineSpacingRule, $p.Format.LineSpacing))
  }
}
[void]$sb.AppendLine('---OUTLINE---')
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '') { continue }
  $st = $p.Style.NameLocal
  if ($st -match '標題|TOC|目錄|圖標題|表標題' -or $t -match '^(圖|表)\d' -or $t -match '^[一二三四五六七八]、' -or $t -match '^\d+\.\d') {
    [void]$sb.AppendLine(("{0}`t{1}" -f $st, $t))
  }
}
[void]$sb.AppendLine('---IMAGES---')
$i = 0
foreach ($s in $doc.InlineShapes) {
  $i++
  $p = $s.Range.Paragraphs.Item(1)
  $next = $p.Next()
  $cap = ''
  if ($next) { $cap = ($next.Range.Text -replace "[\r\a]", '').Trim() }
  [void]$sb.AppendLine(("IMG{0} W={1:N1} H={2:N1} CAP={3}" -f $i, $s.Width, $s.Height, $cap))
}
[void]$sb.AppendLine('---TABLES---')
$ti = 0
foreach ($tb in $doc.Tables) {
  $ti++
  $w = 0
  try { $w = $tb.PreferredWidth } catch {}
  $first = ($tb.Cell(1,1).Range.Text -replace "[\r\a]", '').Trim()
  [void]$sb.AppendLine(("TBL{0} rows={1} cols={2} first={3}" -f $ti, $tb.Rows.Count, $tb.Columns.Count, $first))
}
[void]$sb.AppendLine('---FLAGS---')
$needles = @(
  '不再為追求','寫入 Word','逐張核對','文字去重','F1 為 0.923','0.55','0.74',
  'STT 重建','這是老師','鏡頭','Whisper','Chrome','OpenCC','10.56','8.49','51.17','51.40',
  '七、參考文獻','八、參考文獻','七、結論','五、進度表','六、成果','摘要','Abstract','關鍵詞',
  '準確率','簡体','软件','信息','默认','实现','图','表','工作指令','內部'
)
$full = $doc.Content.Text
foreach ($n in $needles) {
  $c = ([regex]::Matches($full, [regex]::Escape($n))).Count
  [void]$sb.AppendLine(("HIT {0} = {1}" -f $n, $c))
}
[void]$sb.AppendLine('---SIMPLIFIED SCAN---')
$simp = '为这国过还说时会来对开关实现问题软件信息默认图库网络数据用户界面系统开发测试结果实验'
# scan distinctive simplified chars
$simpChars = @('为','这','国','过','还','说','时','会','来','对','开','关','实','现','问','题','软','件','信','息','默','认','图','库','网','络','数','据','户','界','发','测','试','结','实','验','与','于','后','从','条','则','应','该','经','过','无','法','并','且')
# only report chars that are simplified-only, skip shared chars
$only = @('为','这','国','过','还','说','时','会','来','对','开','关','实','现','问','题','软','件','信','息','默','认','图','库','网','络','数','据','户','发','测','试','结','验','与','于','后','从','条','则','应','该','经','无','并')
# Traditional thesis should not contain these simplified forms. Shared chars like 图/与/后/从/条/则/应/该/经/无/并/后 exist in traditional too? 
# 图 is simplified of 圖; 与 of 與; 于 of 於; 后 of 後; 从 of 從; 条 of 條; 则 of 則; 应 of 應; 该 of 該; 经 of 經; 无 of 無; 并 of 並
$only = @('为','这','国','过','还','说','时','会','来','对','开','关','实','现','问','题','软','件','信','息','默','认','图','库','网','络','数','据','户','发','测','试','结','验','与','于','后','从','条','则','应','该','经','无','并','体','机','术','语','词','汇','录','写','入','层','级','别','项','页','码','标','题','节','章')
$found = @{}
foreach ($ch in $only) {
  if ($full.Contains($ch)) { $found[$ch] = ([regex]::Matches($full, [regex]::Escape($ch))).Count }
}
foreach ($k in ($found.Keys | Sort-Object)) { [void]$sb.AppendLine(("SIMP {0} = {1}" -f $k, $found[$k])) }
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
