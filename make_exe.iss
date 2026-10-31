; 脚本由 Inno Setup 脚本向导生成
; 支持通过命令行参数 /DAppName=Nano /DAppId=... /DExeName=... 动态构建不同品牌

#ifndef AppName
  #define AppName "Phantom"
  #define AppId "{{69C04C06-8471-4A54-AA9E-A270CBF0A6B6}}"
  #define ExeName "phantom.exe"
  #define OutputBase "phantom_win_amd64_setup"
  #define IconFile "assets\images\phantom\app-installer.ico"
  #define TrayIconFile "assets\images\phantom\app-logo.ico"
#endif

[Setup]
; 注: AppId的值为单独标识该应用程序。
AppId={#AppId}
AppName={#AppName}
AppVersion=1.0.10
VersionInfoVersion=1.0.10
AppCopyright=Copyright © 2025 {#AppName}. All rights reserved.
AppPublisher={#AppName}
DefaultDirName={code:GetDefaultDirName}
DefaultGroupName={#AppName}
AllowNoIcons=yes 
DisableProgramGroupPage=yes
OutputDir=.\build
OutputBaseFilename={#OutputBase}
Compression=lzma
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
SetupIconFile={#IconFile}
;要求管理员权限
PrivilegesRequiredOverridesAllowed=commandline
;允许用户通过UAC对话框提升权限

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Default.isl,ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "libcronet.dll"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
; 注意: 不要在任何共享系统文件上使用"Flags: ignoreversion"

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#ExeName}"; IconFilename: "{app}\data\flutter_assets\{#TrayIconFile}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#ExeName}"; IconFilename: "{app}\data\flutter_assets\{#TrayIconFile}"; Tasks: desktopicon

[UninstallDelete]
Type: filesandordirs; Name: "{userappdata}\{#AppName}"
Type: filesandordirs; Name: "{userappdata}\test.vpm.pha"

[Code]
// GetDriveType 返回值：
// 0 = 未知, 1 = 路径不存在, 2 = 可移动介质（软盘/U盘）,
// 3 = 固定硬盘, 4 = 网络驱动器, 5 = 光驱, 6 = RAM 盘
function GetDriveType(lpRootPathName: String): UINT;
  external 'GetDriveTypeW@kernel32.dll stdcall';

function GetDefaultDirName(Param: String): String;
begin
  // 仅当 D 盘是固定硬盘（类型 = 3）时才默认安装到 D 盘
  if GetDriveType('D:\') = 3 then
    Result := 'D:\Program Files\{#AppName}'
  else
    Result := ExpandConstant('{commonpf64}\{#AppName}');
end;

function IsAppRunning(const FileName: string): Boolean;
var
  FSWbemLocator: Variant;
  FWMIService: Variant;
  FWbemObjectSet: Variant;
begin
  Result := false;
  try
    FSWbemLocator := CreateOleObject('WBEMScripting.SWBEMLocator');
    FWMIService := FSWbemLocator.ConnectServer('', 'root\CIMV2', '', '');
    FWbemObjectSet := FWMIService.ExecQuery(Format('SELECT Name FROM Win32_Process Where Name="%s"', [FileName]));
    Result := (FWbemObjectSet.Count > 0);
    FWbemObjectSet := Unassigned;
    FWMIService := Unassigned;
    FSWbemLocator := Unassigned;
  except
  end;
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  if IsAppRunning('{#ExeName}') then
  begin
      MsgBox('检测到 {#AppName} 程序正在运行，请手动关闭后重新运行卸载程序。', mbConfirmation, MB_YESNO)
      Result := False;
  end;
end;
