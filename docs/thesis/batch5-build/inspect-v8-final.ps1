$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
try {
  $ps = $doc.PageSetup
  Write-Output ("PAGES={0}" -f $doc.ComputeStatistics(2))
  Write-Output ("WORDS={0}" -f $doc.ComputeStatistics(0))
  Write-Output ("CHARS={0}" -f $doc.ComputeStatistics(3))
  Write-Output ("PARAS={0}" -f $doc.Paragraphs.Count)
  Write-Output ("TABLES={0}" -f $doc.Tables.Count)
  Write-Output ("IMAGES={0}" -f $doc.InlineShapes.Count)
  Write-Output ("FIELDS={0}" -f $doc.Fields.Count)
  Write-Output ("MARGIN_L={0:N2} R={1:N2} T={2:N2} B={3:N2}" -f $ps.LeftMargin, $ps.RightMargin, $ps.TopMargin, $ps.BottomMargin)
  Write-Output ("FOOTER={0:N2} PAGEW={1:N2} PAGEH={2:N2}" -f $ps.FooterDistance, $ps.PageWidth, $ps.PageHeight)
  $body = $null
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $t = (($p.Range.Text -replace "[\r\a]", '').Trim())
    if ($p.Style.NameLocal -eq '標題 1' -and $t -eq '一、背景及研究動機') { $body = $p; break }
  }
  if ($null -eq $body) { throw 'body heading missing' }
  Write-Output ("BODY_FONT_FE={0} ASCII={1} SIZE={2} LINE={3} RULE={4}" -f $body.Range.Font.NameFarEast, $body.Range.Font.NameAscii, $body.Range.Font.Size, $body.Format.LineSpacing, $body.Format.LineSpacingRule)
  $sample = $body.Next()
  Write-Output ("SAMPLE_STYLE={0} FE={1} ASCII={2} SIZE={3} LINE={4} RULE={5}" -f $sample.Style.NameLocal, $sample.Range.Font.NameFarEast, $sample.Range.Font.NameAscii, $sample.Range.Font.Size, $sample.Format.LineSpacing, $sample.Format.LineSpacingRule)
  $cover = $doc.Paragraphs.Item(1)
  Write-Output ("COVER1={0} STYLE={1}" -f (($cover.Range.Text -replace "[\r\a]", '').Trim()), $cover.Style.NameLocal)
}
finally {
  $doc.Close($false)
  $word.Quit()
}
