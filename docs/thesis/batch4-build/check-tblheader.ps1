$ErrorActionPreference = 'Stop'
$Src = 'C:\Users\cwps1\OneDrive\Desktop\資訊工程系-實務專題_v7.docx'
$tmp = Join-Path $env:TEMP 'v7-docx-unzip'
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory $tmp | Out-Null
Copy-Item $Src (Join-Path $tmp 'thesis.zip')
Expand-Archive (Join-Path $tmp 'thesis.zip') (Join-Path $tmp 'x') -Force
$xml = [IO.File]::ReadAllText((Join-Path $tmp 'x\word\document.xml'))
$headers = ([regex]::Matches($xml, 'tblHeader')).Count
$tables = ([regex]::Matches($xml, '<w:tbl>')).Count
Write-Output "TABLES=$tables TBLHEADER=$headers"
