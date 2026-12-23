$ErrorActionPreference = 'Stop'
$DocPath = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-recovered-search.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($DocPath, $false, $true)
$text = $doc.Content.Text
$doc.Close($false)
$word.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
[System.IO.File]::WriteAllText('C:\Users\cwps1\AppData\Local\Temp\v7-recovered-text.txt', $text, [System.Text.UTF8Encoding]::new($false))
$needles = @('5/13','5／13','5 / 13','10/10','10／10','5/10','5／10','41','C01','C09','圖目錄','表目錄','目錄','F1','0.74','0.55','94.8','85.1','86.7','65.9','1.3485','Abstract','關鍵詞','研究問題')
$sb = New-Object System.Text.StringBuilder
foreach ($n in $needles) {
  $count = ([regex]::Matches($text, [regex]::Escape($n))).Count
  [void]$sb.AppendLine(("COUNT [{0}] = {1}" -f $n, $count))
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
Write-Output $Out
