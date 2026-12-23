$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-eq-linear.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
for ($i = 1; $i -le $doc.OMaths.Count; $i++) {
  $eq = $doc.OMaths.Item($i)
  $eq.Linearize()
  [void]$sb.AppendLine(("EQ{0} {1}" -f $i, $eq.Range.Text))
  $eq.BuildUp()
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
