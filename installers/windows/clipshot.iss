; Inno Setup script for the ClipShot Windows installer.
; Built by .github/workflows/release.yml:  iscc /DAppVersion=1.2.3 installers\windows\clipshot.iss

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define AppName "ClipShot"
#define AppExe  "ClipShot.exe"

[Setup]
; Keep this GUID stable forever: it's how Windows recognises "the same app" when updating.
AppId={{B3A1F0C2-6B1E-4F57-9C5B-2D7E4A8F1C30}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=ClipShot
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\..\dist
OutputBaseFilename=ClipShot-Windows-Setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Installs for the current user by default (no admin prompt); the user can still choose "all users".
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Updating while ClipShot sits in the tray: close it first, don't force a reboot.
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Start ClipShot"; Flags: nowait postinstall skipifsilent
