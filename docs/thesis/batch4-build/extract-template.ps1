$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\Downloads\資訊工程系-實務專題一報告內容參考.doc'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\thesis-format-ref-plain.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$ps = $doc.PageSetup
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine(("MARGINS L={0:N2} R={1:N2} T={2:N2} B={3:N2} FOOTER={4:N2} PAGEW={5:N2} PAGEH={6:N2}" -f $ps.LeftMargin, $ps.RightMargin, $ps.TopMargin, $ps.BottomMargin, $ps.FooterDistance, $ps.PageWidth, $ps.PageHeight))
[void]$sb.AppendLine($doc.Content.Text)
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
