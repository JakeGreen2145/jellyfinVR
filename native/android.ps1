$ErrorActionPreference='Stop'
$java=(Get-Item .tools/jdk-17*).FullName + '/bin/java.exe'
$sdk=if ($env:ANDROID_HOME) {$env:ANDROID_HOME} else {"$env:LOCALAPPDATA/Android/Sdk"}
$bt=(Get-ChildItem "$sdk/build-tools" -Directory | Sort-Object Name -Descending | Select-Object -First 1).FullName
function Invoke-CheckedTool {
    param($Program,[string[]]$Parameters)
    & $Program @Parameters
    if ($LASTEXITCODE) { throw "$Program failed ($LASTEXITCODE)" }
}
Invoke-CheckedTool $java @('-jar','.tools/apktool.jar','d','-s','-f','-o','.tools/decoded','.tools/unsigned.apk')
$manifest="$PWD/.tools/decoded/AndroidManifest.xml"
$features=@"
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="com.oculus.permission.HAND_TRACKING"/>
    <uses-feature android:name="android.hardware.microphone" android:required="false"/>
    <uses-feature android:name="oculus.software.handtracking" android:required="false"/>
    <uses-feature android:name="com.oculus.feature.PASSTHROUGH" android:required="false"/>
    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>
    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
    <uses-feature android:name="android.hardware.vr.headtracking" android:version="1" android:required="true"/>
    <uses-permission android:name="org.khronos.openxr.permission.OPENXR"/>
    <uses-permission android:name="org.khronos.openxr.permission.OPENXR_SYSTEM"/>
    <queries>
        <provider android:authorities="org.khronos.openxr.runtime_broker;org.khronos.openxr.system_runtime_broker"/>
        <intent><action android:name="org.khronos.openxr.OpenXRRuntimeService"/></intent>
        <intent><action android:name="org.khronos.openxr.OpenXRApiLayerService"/></intent>
    </queries>
    <application android:usesCleartextTraffic="true"
"@
$categories=@"
    <category android:name="android.intent.category.LAUNCHER"/>
                <category android:name="com.oculus.intent.category.VR"/>
                <category android:name="org.khronos.openxr.intent.category.IMMERSIVE_HMD"/>
"@
$xml=[IO.File]::ReadAllText($manifest).Replace('<application ',$features+' ').Replace('<category android:name="android.intent.category.LAUNCHER"/>',$categories)
$xml=$xml.Replace('<profileable','<meta-data android:name="com.oculus.supportedDevices" android:value="quest2|questpro|quest3|quest3s"/><profileable')
$xml=$xml.Replace('org.jellyfinvr.client.fileprovider" android:exported="false" android:name="androidx.startup','org.jellyfinvr.client.androidx-startup" android:exported="false" android:name="androidx.startup')
$xml=$xml.Replace('android:version="\','android:version="')
[IO.File]::WriteAllText($manifest,$xml)
Invoke-CheckedTool $java @('-jar','.tools/apktool.jar','b','.tools/decoded','-o','.tools/rebuilt.apk')
Invoke-CheckedTool "$bt/zipalign.exe" @('-f','4','.tools/rebuilt.apk','.tools/aligned.apk')
$signer="$bt/lib/apksigner.jar"
Invoke-CheckedTool $java @('-jar',$signer,'sign','--v4-signing-enabled','false','--ks','.tools/editor_data/keystores/debug.keystore','--ks-pass','pass:android','--out','dist/JellyfinVR-arm64.apk','.tools/aligned.apk')
Invoke-CheckedTool $java @('-jar',$signer,'verify','--verbose','dist/JellyfinVR-arm64.apk')
