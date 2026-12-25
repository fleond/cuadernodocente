#ifndef MyAppVersion
  #define MyAppVersion "2.0.0"
#endif
#ifndef MyAppName
  #define MyAppName "Cuaderno del docente"
#endif
#ifndef BuildDir
  #define BuildDir "..\flutter_app\build\windows\x64\runner\Release"
#endif
#ifndef OutDir
  #define OutDir "..\flutter_app\dist-win"
#endif
#ifndef OutputBase
  #define OutputBase "Cuaderno-del-docente-Setup"
#endif
#ifndef IconPath
  #define IconPath "..\flutter_app\windows\runner\resources\app_icon.ico"
#endif

[Setup]
AppId={{C6B4E52D-9A14-4F7A-9B3C-6E1F88A0C4D1}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=Cuaderno del docente
AppPublisherURL=https://github.com/fleond/cuadernodocente
AppSupportURL=https://github.com/fleond/cuadernodocente/issues
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
LicenseFile=..\LICENSE
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir={#OutDir}
OutputBaseFilename={#OutputBase}
SetupIconFile={#IconPath}
UninstallDisplayIcon={app}\cuaderno_docente_flutter.exe
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\cuaderno_docente_flutter.exe"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\cuaderno_docente_flutter.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\cuaderno_docente_flutter.exe"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
