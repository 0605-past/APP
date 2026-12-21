$ErrorActionPreference = 'Stop'
$DocPath = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$OutDir = 'C:\Users\cwps1\AppData\Local\Temp\v8-phase1'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($DocPath, $false, $true)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("PAGES=$($doc.ComputeStatistics(2))")
[void]$sb.AppendLine("WORDS=$($doc.ComputeStatistics(0))")
[void]$sb.AppendLine("CHARS=$($doc.ComputeStatistics(3))")
[void]$sb.AppendLine("PARAS=$($doc.Paragraphs.Count)")
[void]$sb.AppendLine("TABLES=$($doc.Tables.Count)")
[void]$sb.AppendLine("IMAGES=$($doc.InlineShapes.Count)")
[void]$sb.AppendLine("SECTIONS=$($doc.Sections.Count)")
[void]$sb.AppendLine("FIELDS=$($doc.Fields.Count)")
[void]$sb.AppendLine("TOCS=$($doc.TablesOfContents.Count)")

$headingLines = New-Object System.Text.StringBuilder
$paraLines = New-Object System.Text.StringBuilder
$i = 0
foreach ($p in $doc.Paragraphs) {
  $i++
  $style = $p.Style.NameLocal
  $text = ($p.Range.Text -replace "[\r\a\v]", '').Trim()
  $page = $p.Range.Information(3)
  $chars = $text.Length
  if ($style -match '標題|Heading|目次|圖目錄|表目錄' -or $text -match '^(圖|表)\d' -or $text -match '^第.+章' -or $text -match '^[一二三四五六七八九十]、') {
    [void]$headingLines.AppendLine(("P{0}`tPAGE={1}`tSTYLE={2}`tCHARS={3}`t{4}" -f $i, $page, $style, $chars, $text))
  }
  if ($chars -gt 0) {
    [void]$paraLines.AppendLine(("P{0}`tPAGE={1}`tSTYLE={2}`tCHARS={3}`t{4}" -f $i, $page, $style, $chars, $text))
  }
}

$tableLines = New-Object System.Text.StringBuilder
$t = 0
foreach ($table in $doc.Tables) {
  $t++
  $page = $table.Range.Information(3)
  $rows = $table.Rows.Count
  $cols = $table.Columns.Count
  $first = ($table.Cell(1,1).Range.Text -replace "[\r\a]", '').Trim()
  $prev = $table.Range.Paragraphs.Item(1).Previous()
  $cap = ''
  if ($prev) { $cap = ($prev.Range.Text -replace "[\r\a]", '').Trim() }
  [void]$tableLines.AppendLine(("T{0}`tPAGE={1}`tROWS={2}`tCOLS={3}`tCAP={4}`tFIRST={5}" -f $t, $page, $rows, $cols, $cap, $first))
}

[System.IO.File]::WriteAllText((Join-Path $OutDir 'headings.txt'), $headingLines.ToString(), [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText((Join-Path $OutDir 'paragraphs.txt'), $paraLines.ToString(), [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText((Join-Path $OutDir 'tables.txt'), $tableLines.ToString(), [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText((Join-Path $OutDir 'summary.txt'), $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
Write-Output "OUT=$OutDir"
Write-Output $sb.ToString()
