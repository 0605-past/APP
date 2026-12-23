$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.pdf'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-font-check.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src)
$sb = New-Object System.Text.StringBuilder
$ti = 0
foreach ($tb in $doc.Tables) {
  $ti++
  try { $tb.Rows.Item(1).HeadingFormat = $true } catch { [void]$sb.AppendLine("HEADER_FAIL $ti") }
  $tb.Rows.AllowBreakAcrossPages = $false
}
$latin = 0
$tnr = 0
$other = 0
foreach ($p in $doc.Paragraphs) {
  $t = $p.Range.Text
  if ($t -match '[A-Za-z]') {
    $latin++
    $name = $p.Range.Font.Name
    if ($name -eq 'Times New Roman') { $tnr++ }
    elseif ($latin -le 8) { [void]$sb.AppendLine(("LATIN style={0} font={1} fe={2} text={3}" -f $p.Style.NameLocal, $name, $p.Range.Font.NameFarEast, ($t.Trim().Substring(0, [Math]::Min(40, $t.Trim().Length))))) }
    else { $other++ }
  }
}
[void]$sb.AppendLine("LATIN_PARAS=$latin TNR=$tnr")
foreach ($toc in $doc.TablesOfContents) { $toc.Update() }
$doc.Fields.Update() | Out-Null
$doc.Repaginate()
$pages = $doc.ComputeStatistics(2)
[void]$sb.AppendLine("PAGES=$pages TABLES=$($doc.Tables.Count) IMAGES=$($doc.InlineShapes.Count)")
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [Text.UTF8Encoding]::new($false))
$doc.Save()
$doc.ExportAsFixedFormat($Pdf, 17)
$doc.Close()
$word.Quit()
Write-Output "PAGES=$pages"
