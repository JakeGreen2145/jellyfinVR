$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
foreach ($target in 'windows','linux') {
    Copy-Item README.md "dist/$target/" -Force
    New-Item -ItemType Directory -Force "dist/$target/notices" | Out-Null
    Copy-Item notices/* "dist/$target/notices/" -Force
}
tar.exe -a -cf dist/JellyfinVR-Windows-x64.zip -C dist windows
if ($LASTEXITCODE) {throw 'Windows archive failed'}
tar.exe -czf dist/JellyfinVR-Linux-x64.tar.gz -C dist linux
if ($LASTEXITCODE) {throw 'Linux archive failed'}
Get-FileHash dist/JellyfinVR-Windows-x64.zip,dist/JellyfinVR-Linux-x64.tar.gz,dist/JellyfinVR-arm64.apk | ForEach-Object { $_.Hash.ToLower()+'  '+(Split-Path -Leaf $_.Path) } | Set-Content -Encoding ascii dist/PORTABLE-SHA256SUMS.txt
