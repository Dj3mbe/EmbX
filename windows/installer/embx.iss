#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define Root "..\.."

[Setup]
AppId={{90BFA278-50D4-44CA-8E26-33C6BCC3B206}
AppName=EmbX
AppVersion={#AppVersion}
AppPublisher=BingeKings
AppPublisherURL=https://github.com/Dj3mbe/EmbX
DefaultDirName={autopf}\EmbX
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile={#Root}\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\EmbX.exe
OutputDir={#Root}
OutputBaseFilename=EmbX-Windows-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

; An update can drop a file, so the old copy goes first. Settings and sign-in
; live in AppData and stay.
[InstallDelete]
Type: files; Name: "{app}\*.dll"
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#Root}\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\EmbX"; Filename: "{app}\EmbX.exe"
Name: "{autodesktop}\EmbX"; Filename: "{app}\EmbX.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\EmbX.exe"; Description: "{cm:LaunchProgram,EmbX}"; Flags: nowait postinstall skipifsilent
; EmbX's own updater installs silently and opens EmbX again.
Filename: "{app}\EmbX.exe"; Flags: nowait skipifnotsilent
