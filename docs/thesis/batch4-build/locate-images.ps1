$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$Out = 'C:\Users\cwps1\AppData\Local\Temp\v7-image-locate.txt'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $true)
$sb = New-Object System.Text.StringBuilder
$i = 0
foreach ($s in $doc.InlineShapes) {
  $i++
  $rng = $s.Range
  $page = $rng.Information(3)
  $p = $rng.Paragraphs.Item(1)
  $t = ($p.Range.Text -replace "[\r\a]", '').Trim()
  $prev = ''
  if ($p.Previous()) { $prev = ($p.Previous().Range.Text -replace "[\r\a]", '').Trim() }
  [void]$sb.AppendLine(("IMG{0} page={1} W={2:N1} H={3:N1} para={4} prev={5}" -f $i, $page, $s.Width, $s.Height, $t.Substring(0, [Math]::Min(40, $t.Length)), $prev.Substring(0, [Math]::Min(40, $prev.Length))))
}
[void]$sb.AppendLine('---SHAPES---')
[void]$sb.AppendLine(("ShapeCount={0}" -f $doc.Shapes.Count))
[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
$doc.Close($false)
$word.Quit()
Write-Output "WROTE $Out"
