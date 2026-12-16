Unicode True
Name "Jellyfin VR"
OutFile "dist\JellyfinVR-Setup-x64.exe"
InstallDir "$LOCALAPPDATA\Programs\Jellyfin VR"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
!include "LogicLib.nsh"
!include "x64.nsh"
!define APPKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\JellyfinVR"
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK "Jellyfin VR requires 64-bit Windows."
    Abort
  ${EndIf}
FunctionEnd

Section "Jellyfin VR"
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File /r "dist\windows\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortCut "$SMPROGRAMS\Jellyfin VR.lnk" "$INSTDIR\JellyfinVR.exe"
  WriteRegStr HKCU "${APPKEY}" "DisplayName" "Jellyfin VR"
  WriteRegStr HKCU "${APPKEY}" "DisplayVersion" "0.2.0"
  WriteRegStr HKCU "${APPKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${APPKEY}" "DisplayIcon" "$INSTDIR\JellyfinVR.exe"
  WriteRegStr HKCU "${APPKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${APPKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${APPKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  Delete "$SMPROGRAMS\Jellyfin VR.lnk"
  !include ".tools\uninstall-files.nsh"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${APPKEY}"
SectionEnd
