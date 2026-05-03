; 脚本由 Inno Setup 脚本向导生成
; 有关创建 Inno Setup 脚本文件的更多信息，请查阅帮助文档！

[Setup]
; 注: AppId的值为单独标识该应用程序。
; 不要为其他安装程序使用相同的AppId值。
; (生成新的GUID，点击 工具|在IDE中生成GUID。)
AppId={{69C04C06-8471-4A54-AA9E-A270CBF0A6B6}}
AppName=Phantom
AppVersion=1.0.9
VersionInfoVersion=1.0.9
AppCopyright=Copyright © 2025 Phantom. All rights reserved.
AppPublisher=Phantom
DefaultDirName={code:GetDefaultDirName}
DefaultGroupName=Phantom
AllowNoIcons=yes 
DisableProgramGroupPage=yes
OutputDir=.\build
OutputBaseFilename=phantom_win_amd64_setup
Compression=lzma
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
SetupIconFile=assets\images\app-installer.ico
;要求管理员权限
PrivilegesRequiredOverridesAllowed=commandline
;允许用户通过UAC对话框提升权限

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "libcore.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "libcronet.dll"; DestDir: "{app}"; Flags: ignoreversion
; 注意: 不要在任何共享系统文件上使用"Flags: ignoreversion"

[Icons]
Name: "{autoprograms}\Phantom"; Filename: "{app}\phantom.exe"; IconFilename: "{app}\data\flutter_assets\assets\images\app-logo.ico"
Name: "{autodesktop}\Phantom"; Filename: "{app}\phantom.exe"; IconFilename: "{app}\data\flutter_assets\assets\images\app-logo.ico"; Tasks: desktopicon

; [Run]
; Filename: "{app}\phantom.exe"; Description: "{cm:LaunchProgram,Phantom}"; Flags: nowait postinstall skipifsilent

[Dirs]
; 为 WebView2 创建可写的用户数据目录，避免安装到 Program Files 后无写权限
Name: "{userappdata}\Nano\WebView2Data"; Permissions: users-full

[Registry]
; 设置 WebView2 用户数据目录环境变量（当前用户），使 WebView2 不写入 Program Files
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "WEBVIEW2_USER_DATA_FOLDER"; ValueData: "{userappdata}\Nano\WebView2Data"; Flags: preservestringtype

[UninstallDelete]
Type: filesandordirs; Name: "{userappdata}\test.vpm.pha"
Type: filesandordirs; Name: "{userappdata}\Nano\WebView2Data"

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
    Result := 'D:\Program Files\Phantom'
  else
    Result := ExpandConstant('{commonpf64}\Phantom');
end;

function IsAppRunning(const FileName: string): Boolean;
var
  FWMIService: Variant;
  FSWbemLocator: Variant;
  FWbemObjectSet: Variant;
begin
  Result := false;
  try
    FSWbemLocator := CreateOleObject('WbemScripting.SWbemLocator');
    FWMIService := FSWbemLocator.ConnectServer('', 'root\CIMV2', '', '');
    FWbemObjectSet := FWMIService.ExecQuery(Format('SELECT Name FROM Win32_Process WHERE Name="%s"',[FileName]));
    Result := (FWbemObjectSet.Count > 0);
  except
    Result := false;
  end;
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  if IsAppRunning('phantom.exe') then
  begin
      MsgBox('检测到 Phantom 程序正在运行，请手动关闭后重新运行卸载程序。', mbConfirmation, MB_YESNO)
      Result := False;
  end;
end;
