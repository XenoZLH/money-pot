; ISCC /DPayloadDir=<complete Windows release> /O<output> MoneyPot.iss
#ifndef PayloadDir
  #error Supply the Windows release folder via /DPayloadDir.
#endif
#ifndef RuntimeDir
  #define RuntimeDir PayloadDir
#endif
#ifndef FlutterLicense
  #define FlutterLicense PayloadDir + "\license.windows_flutter.md"
#endif
#define ExeVersion GetVersionNumbersString(PayloadDir + "\money_pot.exe")
#define ProductVersion GetStringFileInfo(PayloadDir + "\money_pot.exe", "ProductVersion")
#define AppVersion Copy(ProductVersion, 1, Pos("+", ProductVersion) - 1)
#if AppVersion == ""
  #error Expected a Flutter product version such as 1.0.1+3.
#endif

[Setup]
; Keep this identity and installation scope across versions.
AppId={{7B9E7535-3D5B-4F03-8C76-31FC10049060}
AppName=存钱罐
AppVersion={#AppVersion}
AppPublisher=Money Pot
VersionInfoVersion={#ExeVersion}
VersionInfoDescription=存钱罐离线安装程序
DefaultDirName={localappdata}\Programs\MoneyPot
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableDirPage=yes
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\money_pot.exe
OutputBaseFilename=MoneyPot-{#AppVersion}-windows-x64-Setup
Compression=lzma2
SolidCompression=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "zhCN"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; Flags: unchecked

[Files]
Source: "..\..\..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\money_pot.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\flutter_windows.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PayloadDir}\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#RuntimeDir}\msvcp140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#RuntimeDir}\vcruntime140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#RuntimeDir}\vcruntime140_1.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#FlutterLicense}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\存钱罐"; Filename: "{app}\money_pot.exe"; WorkingDir: "{app}"
Name: "{userdesktop}\存钱罐"; Filename: "{app}\money_pot.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\money_pot.exe"; Description: "启动存钱罐"; Flags: postinstall nowait skipifsilent
