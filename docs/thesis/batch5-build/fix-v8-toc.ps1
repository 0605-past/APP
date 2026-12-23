$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.docx'
$Pdf = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v8.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $word.Documents.Open($Src, $false, $false)
function Get-ParaText($p) { return (($p.Range.Text -replace "[\r\a]", '').Trim()) }
try {
  $bodyStart = 0
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    if ($p.Style.NameLocal -eq '標題 1' -and (Get-ParaText $p) -eq '七、結論與未來展望') { $bodyStart = $i; break }
  }
  if ($bodyStart -eq 0) { throw 'chapter 7 not found' }
  for ($i = $bodyStart; $i -le $doc.Paragraphs.Count; $i++) {
    $p = $doc.Paragraphs.Item($i)
    $t = Get-ParaText $p
    if ($t.StartsWith('RQ2：') -or $t.StartsWith('RQ3：')) {
      $p.Style = '內文 (Web)'
      $p.OutlineLevel = 10
      $p.Range.Font.NameFarEast = '標楷體'
      $p.Range.Font.NameAscii = 'Times New Roman'
      $p.Range.Font.Size = 14
      $p.Range.Font.Bold = $false
      Write-Output "RESTYLED $t"
    }
    if ($t.StartsWith('八、參考文獻[1]')) {
      $ref1 = $t.Substring('八、參考文獻'.Length)
      $r = $p.Range.Duplicate
      $r.MoveEnd(1, -1) | Out-Null
      $r.Text = '八、參考文獻'
      $p.Style = '標題 1'
      $ins = $p.Range.Duplicate
      $ins.Collapse(0) | Out-Null
      $ins.InsertAfter($ref1 + "`r")
      Write-Output 'SPLIT REFERENCES'
    }
  }
  $last = $doc.Paragraphs.Item($doc.Paragraphs.Count)
  if ((Get-ParaText $last) -eq '' -and $last.Style.NameLocal -eq '標題 1') {
    $last.Range.Delete() | Out-Null
    Write-Output 'DELETED EMPTY HEADING'
  }
  $cap = $null
  for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
    if ((Get-ParaText $doc.Paragraphs.Item($i)) -eq '圖4-12 課堂摘要與複習測驗') { $cap = $doc.Paragraphs.Item($i); break }
  }
  if ($null -ne $cap) {
    $prev = $cap.Previous()
    if ($prev.Range.InlineShapes.Count -gt 0) {
      $pic = $prev.Range.InlineShapes.Item(1)
      $pic.LockAspectRatio = $true
      $pic.Width = 430
      Write-Output ("WIDENED FIG412 W={0:N1} H={1:N1}" -f $pic.Width, $pic.Height)
    }
  }
  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  $doc.Fields.Update() | Out-Null
  foreach ($toc in $doc.TablesOfContents) { $toc.Update() | Out-Null }
  $doc.Repaginate()
  $doc.Save()
  $doc.ExportAsFixedFormat($Pdf, 17)
  Write-Output ("PAGES={0}" -f $doc.ComputeStatistics(2))
}
finally {
  $doc.Close($true)
  $word.Quit()
}
