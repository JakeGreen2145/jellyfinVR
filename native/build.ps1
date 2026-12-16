param([string[]]$Platforms=@('Windows Desktop','Linux','Android'))
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$godot=(Get-Item .tools/Godot_v4.6.3-stable_win64_console.exe).FullName
foreach ($dir in 'dist/windows','dist/linux') { New-Item -Force -ItemType Directory $dir | Out-Null }
New-Item -Force -ItemType File 'dist/.gdignore' | Out-Null
foreach ($platform in $Platforms) {
    $log=".tools/build-"+$platform.Replace(' ','')+".log"
    Start-Process -WindowStyle Hidden -FilePath $godot -ArgumentList "--headless --xr-mode off --export-release `"$platform`"" -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru -Wait | ForEach-Object {
        if ($_.ExitCode -or (Select-String -Path "$log.err" -Pattern 'ERROR:')) { Get-Content "$log.err"; throw "$platform export failed" }
    }
    if ($platform -eq 'Linux' -and (Test-Path 'dist/linux/vlc/plugins/plugins.dat')) { Remove-Item -LiteralPath 'dist/linux/vlc/plugins/plugins.dat' }
    if ($platform -eq 'Android') { & "$PSScriptRoot/android.ps1" }
}
