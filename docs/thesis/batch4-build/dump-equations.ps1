$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-equations.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$i = 0
foreach ($eq in $doc.OMaths) {
  $i++
  $t = ($eq.Range.Text -replace "[\r\a]", ' ').Trim()
  [void]$sb.AppendLine(("EQ{0} PAGE={1} {2}" -f $i, $eq.Range.Information(3), $t))
}
[void]$sb.AppendLine("EQCOUNT=$i")
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
