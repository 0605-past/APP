$ErrorActionPreference = 'Stop'
$t = [IO.File]::ReadAllText('C:\Users\cwps1\AppData\Local\Temp\v7-thesis-text.txt')
$t = $t -replace "`r`n", "`n" -replace "`r", "`n"
[IO.File]::WriteAllText('C:\Users\cwps1\AppData\Local\Temp\v7-thesis-text-lines.txt', $t, [Text.UTF8Encoding]::new($false))
$bytes = [IO.File]::ReadAllBytes('C:\Users\cwps1\AppData\Local\Temp\thesis-format-ref-plain.txt')
$head = ($bytes[0..([Math]::Min(31, $bytes.Length-1))] | ForEach-Object { $_.ToString('X2') }) -join ' '
Write-Output ("THESIS_CHARS=" + $t.Length)
Write-Output ("TEMPLATE_BYTES=" + $bytes.Length + " HEAD=" + $head)
# try decode
$utf8 = [Text.Encoding]::UTF8.GetString($bytes)
$utf16 = [Text.Encoding]::Unicode.GetString($bytes)
[IO.File]::WriteAllText('C:\Users\cwps1\AppData\Local\Temp\thesis-format-ref-utf8try.txt', $utf8, [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText('C:\Users\cwps1\AppData\Local\Temp\thesis-format-ref-utf16try.txt', $utf16, [Text.UTF8Encoding]::new($false))
Write-Output ("UTF8_START=" + $utf8.Substring(0, [Math]::Min(80, $utf8.Length)))
Write-Output ("UTF16_START=" + $utf16.Substring(0, [Math]::Min(80, $utf16.Length)))
