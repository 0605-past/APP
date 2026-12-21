$ErrorActionPreference = 'Stop'
$DocPath = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-recovered-map.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($DocPath, $false, $true)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("PAGES=$($doc.ComputeStatistics(2))")
[void]$sb.AppendLine("TABLES=$($doc.Tables.Count)")
[void]$sb.AppendLine("IMAGES=$($doc.InlineShapes.Count)")
[void]$sb.AppendLine("TOCS=$($doc.TablesOfContents.Count)")
[void]$sb.AppendLine("TOFS=$($doc.TablesOfFigures.Count)")
$ps = $doc.PageSetup
[void]$sb.AppendLine(("MARGINS L={0:N2} R={1:N2} T={2:N2} B={3:N2} FOOTER={4:N2}" -f $ps.LeftMargin, $ps.RightMargin, $ps.TopMargin, $ps.BottomMargin, $ps.FooterDistance))
$i = 0
foreach ($s in $doc.InlineShapes) {
  $i++
  $para = $s.Range.Paragraphs.Item(1)
  $next = $para.Next()
  $cap = ''
  if ($next) { $cap = ($next.Range.Text -replace "[\r\a]", '').Trim() }
  $page = $s.Range.Information(3)
  [void]$sb.AppendLine(("IMG{0} PAGE={1} W={2:N1} H={3:N1} CAP={4}" -f $i, $page, $s.Width, $s.Height, $cap))
}
$needles = @(
  '10.56%',
  '8.49%',
  '51.17%',
  '51.40%',
  '0.923',
  '5/13',
  '10/10',
  '不再為追求較佳數據',
  '寫入 Word 前應逐張核對',
  'CER 不是辨識準確率',
  'ecdf885',
  '鏡頭',
  'Whisper'
)
foreach ($n in $needles) {
  $rng = $doc.Content
  $find = $rng.Find
  $find.ClearFormatting() | Out-Null
  $find.Text = $n
  $find.Forward = $true
  $find.Wrap = 0
  $count = 0
  while ($find.Execute()) { $count++ }
  [void]$sb.AppendLine(("FIND [{0}] = {1}" -f $n, $count))
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close($false)
$word.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
Write-Output "MAP=$Out"
Write-Output "PDF=$Pdf"
