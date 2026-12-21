$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-uncited.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$full = $doc.Content.Text
$refsAt = $full.LastIndexOf('八、參考文獻')
$body = if ($refsAt -gt 0) { $full.Substring(0, $refsAt) } else { $full }
$sb = New-Object System.Text.StringBuilder
foreach ($n in @('葉其璋','Vaswani','Attention','SUS','Brooke','Sentence-BERT','Reimers','NotebookLM','Flutter','Supabase','PostgreSQL','n8n','Gemini','Karpukhin','Kung','Malkov','OpenCC','faster-whisper')) {
  [void]$sb.AppendLine(("BODY {0}={1}" -f $n, ([regex]::Matches($body, [regex]::Escape($n))).Count))
}
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
