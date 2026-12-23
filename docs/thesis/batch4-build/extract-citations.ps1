$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-citations.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$inRefs = $false
foreach ($p in $doc.Paragraphs) {
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  if ($t -eq '八、參考文獻') { $inRefs = $true; continue }
  if ($inRefs -and $t -ne '') { [void]$sb.AppendLine("REF $t") }
  elseif (-not $inRefs -and $t -match '（[^）]*20\d\d|（[^）]*19\d\d|等，20|等，19') {
    [void]$sb.AppendLine("CITE $t")
  }
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
