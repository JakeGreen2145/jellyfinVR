$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
foreach ($target in 'windows','linux') {
    Copy-Item README.md "dist/$target/" -Force
    New-Item -ItemType Directory -Force "dist/$target/notices" | Out-Null
    Copy-Item notices/* "dist/$target/notices/" -Force
}
$payload=(Resolve-Path dist/windows).Path
$manifest=foreach ($file in Get-ChildItem -LiteralPath $payload -Recurse -File) {
    'Delete "$INSTDIR'+$file.FullName.Substring($payload.Length).Replace('$','$$')+'"'
}
$manifest+=foreach ($folder in Get-ChildItem -LiteralPath $payload -Directory -Recurse | Sort-Object FullName -Descending) {
    'RMDir "$INSTDIR'+$folder.FullName.Substring($payload.Length).Replace('$','$$')+'"'
}
$manifest | Set-Content -Encoding UTF8 .tools/uninstall-files.nsh
& .tools/nsis/Bin/makensis.exe /V2 windows.nsi
if ($LASTEXITCODE) { throw 'Windows installer failed' }
wsl.exe --exec bash ./debian.sh
if ($LASTEXITCODE) { throw 'Debian packaging failed' }
Get-FileHash dist/JellyfinVR-Setup-x64.exe,dist/JellyfinVR-amd64.deb,dist/JellyfinVR-arm64.apk | ForEach-Object { $_.Hash.ToLower()+'  '+(Split-Path -Leaf $_.Path) } | Set-Content -Encoding ascii dist/SHA256SUMS.txt
