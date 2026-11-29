; Inno Setup 6 script for mkeditg, the graphical mkedit.
; Build it with installer\build-installer.bat (see installer\README.md); it needs a 64 bit build in ..\build.

#ifndef MyVersion
  #define MyVersion "0.0.0"
#endif
#define MyName "mkeditg"
#define MyExe "mkeditg.exe"

#if !FileExists(SourcePath + "..\build\" + MyExe)
  #error "..\build\mkeditg.exe is missing: run build.bat first (a 64 bit compiler)."
#endif

[Setup]
; the id marks this program for upgrades and the uninstaller: never change it
AppId={{6B0E5B3A-2F7B-4F0C-9A5E-3C1D7E5F2A41}
AppName={#MyName}
AppVersion={#MyVersion}
AppVerName={#MyName} {#MyVersion}
AppPublisher=mkedit
AppPublisherURL=https://github.com/mythicalkingdom/mkedit
AppSupportURL=https://github.com/mythicalkingdom/mkedit/issues
AppUpdatesURL=https://github.com/mythicalkingdom/mkedit/releases
DefaultDirName={autopf}\{#MyName}
DefaultGroupName={#MyName}
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
OutputDir=Output
OutputBaseFilename=mkeditg-{#MyVersion}-setup
SetupIconFile=..\gui\mkeditg.ico
UninstallDisplayIcon={app}\{#MyExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; a per user install by default (no administrator needed); the dialog lets the user choose all users
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; Flags: unchecked

[Files]
Source: "..\build\{#MyExe}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\mkedit.cfg"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyName}"; Filename: "{app}\{#MyExe}"
Name: "{autodesktop}\{#MyName}"; Filename: "{app}\{#MyExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyExe}"; Description: "Start {#MyName}"; Flags: nowait postinstall skipifsilent
