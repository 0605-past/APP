$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-latin-runs.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$counts = @{}
$bad = 0
$checked = 0
foreach ($p in $doc.Paragraphs) {
  $rng = $p.Range
  $text = $rng.Text
  if ($text -notmatch '[A-Za-z]') { continue }
  $chars = $rng.Characters
  $limit = [Math]::Min($chars.Count, 400)
  for ($i = 1; $i -le $limit; $i++) {
    $ch = $chars.Item($i).Text
    if ($ch -match '[A-Za-z]') {
      $checked++
      $font = $chars.Item($i).Font.Name
      if (-not $counts.ContainsKey($font)) { $counts[$font] = 0 }
      $counts[$font]++
      if ($font -ne 'Times New Roman' -and $bad -lt 12) {
        $bad++
        [void]$sb.AppendLine(("BAD font={0} style={1} ch={2} para={3}" -f $font, $p.Style.NameLocal, $ch, ($text.Trim().Substring(0, [Math]::Min(36, $text.Trim().Length)))))
      }
      break
    }
  }
}
foreach ($k in ($counts.Keys | Sort-Object)) { [void]$sb.AppendLine(("FONT {0} = {1}" -f $k, $counts[$k])) }
[void]$sb.AppendLine("CHECKED=$checked")
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
