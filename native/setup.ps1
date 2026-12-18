$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force .tools,.tools/editor_data | Out-Null
function Get-PinnedFile {
    param($Name,$Url,$Hash)
    $dest=Join-Path "$PWD/.tools" $Name
    if (!(Test-Path $dest) -or (Get-FileHash $dest).Hash -ne $Hash) {
        curl.exe --fail --location --retry 3 --output $dest $Url
        if ($LASTEXITCODE -or (Get-FileHash $dest).Hash -ne $Hash) {throw "Download or checksum failed for $Name"}
    }
}
$root='https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_'
Get-PinnedFile win64.exe.zip ($root+'win64.exe.zip') E39986A178D585CE7AC198FB8DE6EA436366DC0CC00E594810C2E3E104C04B90
Get-PinnedFile export_templates.tpz ($root+'export_templates.tpz') 3FBE2C0E2DEC9D537AB9EC97BCF8DA91DCF23357FC51F67092DD068D839290A8
Get-PinnedFile vlc.zip https://github.com/xiSage/godot-vlc/releases/download/v1.4.1/godot-vlc_v1.4.1.zip 0FE8C91B0133E7D2CB00B26A6F65C9417B01B826608D0457EF84EC7D84910FC1
Get-PinnedFile apktool.jar https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar DBF930B076C6B9BE08D57C449CACEFC3BDD6B71EBD59B3066FC0E1F5B14F9423
Get-PinnedFile jdk.zip 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_x64_windows_hotspot_17.0.21.1_2.zip' EAFBA0944F777ABDC74D5AAD16049C9B5A1275B6CE99E2939BA9F7F3E6F08C87
Get-PinnedFile nsis.7z https://github.com/electron-userland/electron-builder-binaries/releases/download/nsis-3.0.4.1/nsis-3.0.4.1.7z 9877DF902530F96357D13A7A31AE2B9DF67F48B11FFC9A1700A7C961574EC5FA
& 7z.exe x .tools/nsis.7z '-o.tools\nsis' -y
if ($LASTEXITCODE) {throw 'NSIS extraction failed'}
foreach ($file in 'win64.exe.zip','jdk.zip') {
    tar.exe -xf ".tools/$file" -C .tools
    if ($LASTEXITCODE) {throw "Extraction failed for $file"}
}
tar.exe -xf .tools/export_templates.tpz -C .tools templates/windows_release_x86_64.exe templates/linux_release.x86_64 templates/android_release.apk
if ($LASTEXITCODE) {throw "Template extraction failed"}
tar.exe -xf .tools/vlc.zip
if ($LASTEXITCODE) {throw "VLC extraction failed"}
wsl.exe --exec bash ./build-audio.sh
if ($LASTEXITCODE) {throw "Discrete audio extension build failed"}
New-Item -ItemType File -Force .tools/_sc_ | Out-Null
$jdk=(Get-Item .tools/jdk-17*).FullName.Replace('\','/')
$sdk=if ($env:ANDROID_HOME) {$env:ANDROID_HOME} else {"$env:LOCALAPPDATA/Android/Sdk"}
$sdk=$sdk.Replace('\','/')
$settings=@"
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/java_sdk_path = "$jdk"
export/android/android_sdk_path = "$sdk"
"@
[IO.File]::WriteAllText("$PWD/.tools/editor_data/editor_settings-4.6.tres",$settings)
& .tools/Godot_v4.6.3-stable_win64_console.exe --headless --xr-mode off --import
if ($LASTEXITCODE) {throw 'Godot import failed'}
