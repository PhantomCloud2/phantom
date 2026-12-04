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
AppVersion=2.0.2
VersionInfoVersion=2.0.2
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
UninstallDisplayIcon={app}\{#ExeName}
;要求管理员权限
PrivilegesRequiredOverridesAllowed=commandline
;允许用户通过UAC对话框提升权限

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Default.isl,ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.pdb,*.lib,*.exp"; Flags: ignoreversion recursesubdirs createallsubdirs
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

function HasVCRuntime(): Boolean;
var
  SysDir: String;
  OldRedirState: Boolean;
begin
  SysDir := ExpandConstant('{sys}\');
  if IsWin64 then
    OldRedirState := EnableFsRedirection(False);
  try
    Result := FileExists(SysDir + 'vcruntime140_1.dll') and
              FileExists(SysDir + 'vcruntime140.dll') and
              FileExists(SysDir + 'msvcp140.dll');
  finally
    if IsWin64 then
      EnableFsRedirection(OldRedirState);
  end;
end;

function InitializeSetup(): Boolean;
var
  IsChinese: Boolean;
  InstructionText: String;
  BodyText: String;
  ButtonLabels: TArrayOfString;
  DialogResult: Integer;
  ErrorCode: Integer;
begin
  if not HasVCRuntime() then
  begin
    // GetUILanguage 为 Inno Setup 内置函数，在 InitializeSetup 阶段可用；
    // 低 10 位 ($3FF) 为主语言 ID，0x04 = 中文
    IsChinese := (GetUILanguage() and $3FF) = $04;
    SetArrayLength(ButtonLabels, 3);

    if IsChinese then
    begin
      InstructionText := '{#AppName} 无法安装，检测到电脑缺少 Microsoft Visual C++ 运行库。';
      BodyText := '请点击「下载运行库」完成安装后，再点击「重新检测」继续安装。';
      ButtonLabels[0] := '下载运行库';
      ButtonLabels[1] := '重新检测';
      ButtonLabels[2] := '关闭软件';
    end
    else
    begin
      InstructionText := '{#AppName} cannot be installed because the Microsoft Visual C++ Redistributable is missing.';
      BodyText := 'Please click "Download Runtime", install it, and then click "Re-check" to continue.';
      ButtonLabels[0] := 'Download Runtime';
      ButtonLabels[1] := 'Re-check';
      ButtonLabels[2] := 'Close';
    end;

    repeat
      DialogResult := SuppressibleTaskDialogMsgBox(
        InstructionText,
        BodyText,
        mbError,
        MB_YESNOCANCEL,
        ButtonLabels,
        0,
        IDCANCEL
      );

      if DialogResult = IDYES then
      begin
        ShellExec(
          'open',
          'https://aka.ms/vs/17/release/vc_redist.x64.exe',
          '',
          '',
          SW_SHOWNORMAL,
          ewNoWait,
          ErrorCode
        );
        if IsChinese then
          BodyText := '已打开运行库下载页面，安装完成后请点击「重新检测」继续安装。'
        else
          BodyText := 'The runtime download has been opened. After installing it, click "Re-check" to continue.';
      end
      else if DialogResult = IDNO then
      begin
        if IsChinese then
          BodyText := '仍未检测到 Microsoft Visual C++ 运行库，请先完成安装后再点击「重新检测」。'
        else
          BodyText := 'Microsoft Visual C++ Redistributable is still not detected. Please install it first, then click "Re-check".';
      end
      else
      begin
        Result := False;
        Exit;
      end;
    until HasVCRuntime();
  end;

  Result := True;
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  if IsAppRunning('{#ExeName}') then
  begin
      MsgBox('检测到 {#AppName} 程序正在运行，请手动关闭后重新运行卸载程序。', mbConfirmation, MB_YESNO);
      Result := False;
  end;
end;
