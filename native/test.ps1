param([string]$FFmpeg='ffmpeg.exe')
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
& $FFmpeg -loglevel error -f lavfi -i 'testsrc2=size=640x360:rate=24' -f lavfi -i anullsrc -t 12 -c:v libx264 -c:a aac -movflags +faststart -y .tools/test.mp4
if ($LASTEXITCODE) {throw 'Unable to generate test clip'}
& $FFmpeg -loglevel error -i .tools/test.mp4 -frames:v 1 -y .tools/test.jpg
if ($LASTEXITCODE) {throw 'Unable to generate test image'}
& $FFmpeg -loglevel error -f lavfi -i 'sine=frequency=220:duration=22' -af 'volume=0.001' -ac 2 -ar 48000 -c:a aac -y .tools/test.m4a
if ($LASTEXITCODE) {throw 'Unable to generate audio-only fixture'}
& $FFmpeg -loglevel error -i .tools/test.mp4 -f lavfi -i 'sine=frequency=500:duration=10' -map 0:v -map 1:a -af 'volume=0.01' -ac 2 -ar 48000 -c:v copy -c:a aac -y .tools/tone7.mp4
if ($LASTEXITCODE) {throw 'Unable to generate spatial audio fixture'}
$fixture=Start-Process node -ArgumentList 'tests/fixture.cjs' -WindowStyle Hidden -RedirectStandardOutput .tools/requests.log -RedirectStandardError .tools/fixture.err -PassThru
try {
    Start-Sleep -Milliseconds 500
    if ($fixture.HasExited) { throw 'Could not start fixture on port 18341' }
    foreach ($suite in 'integration','theater','spaces','immersive','artwork','studio','conduct') {
        $log=".tools/$suite"
        $process=Start-Process .tools/Godot_v4.6.3-stable_win64_console.exe -WindowStyle Hidden -ArgumentList "--xr-mode off --position -3200,-3200 --max-fps 60 --script tests/$suite.gd --quit-after 3000" -RedirectStandardOutput "$log.log" -RedirectStandardError "$log.err" -PassThru -Wait
        Get-Content "$log.log"
        if ($process.ExitCode -or (Select-String -Path "$log.err" -Pattern 'ERROR:') -or !(Select-String -Path "$log.log" -Pattern 'TEST COMPLETED')) {
            Get-Content "$log.err"
            throw "$suite failed"
        }
    }
} finally {
    if (!$fixture.HasExited) {Stop-Process -Id $fixture.Id}
}
