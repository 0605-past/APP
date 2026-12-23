$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
try {
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $t = (($p.Range.Text -replace "[\r\a]", '').Trim())
    if ($t.StartsWith('本研究關注大學課堂')) {
      Write-Output ("BODY FE={0} ASCII={1} SIZE={2} LINE={3} RULE={4} STYLE={5}" -f $p.Range.Font.NameFarEast, $p.Range.Font.NameAscii, $p.Range.Font.Size, $p.Format.LineSpacing, $p.Format.LineSpacingRule, $p.Style.NameLocal)
      break
    }
  }
}
finally {
  $doc.Close($false)
  $word.Quit()
}
