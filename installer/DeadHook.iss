; Dead Hook installer. Build it with tools/installer.sh.
#ifndef Version
  #define Version "1.0.0"
#endif

[Setup]
; Never change AppId: Windows uses it to recognise upgrades.
AppId={{6E0B7C52-3F0D-4B8E-9C57-DEAD400C1990}
AppName=Dead Hook
AppVersion={#Version}
AppVerName=Dead Hook {#Version}
AppPublisher=Dead Hook
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Dead Hook
DisableDirPage=no
DisableProgramGroupPage=yes
; Installs for the current user, so no administrator prompt. Setup offers "all users" as a choice.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\build
OutputBaseFilename=DeadHook-Setup-{#Version}
SetupIconFile=..\assets\icon.ico
UninstallDisplayIcon={app}\DeadHook.exe
UninstallDisplayName=Dead Hook
WizardStyle=modern dark
Compression=lzma2/normal
LZMANumBlockThreads=4
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"

[Files]
Source: "..\build\DeadHook.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "THIRD-PARTY-NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\ASSETS.md"; DestDir: "{app}"; DestName: "Credits.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Dead Hook"; Filename: "{app}\DeadHook.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Dead Hook"; Filename: "{app}\DeadHook.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\DeadHook.exe"; Description: "Play Dead Hook"; Flags: nowait postinstall skipifsilent
; An update started from inside the game brings the game back when it is done.
Filename: "{app}\DeadHook.exe"; Flags: nowait runasoriginaluser; Check: Relaunch

[Code]
function Relaunch: Boolean;
begin
  Result := ExpandConstant('{param:RELAUNCH|0}') = '1';
end;
