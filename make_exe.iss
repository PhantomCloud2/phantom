; 脚本由 Inno Setup 脚本向导生成
; 有关创建 Inno Setup 脚本文件的更多信息，请查阅帮助文档！

[Setup]
; 注: AppId的值为单独标识该应用程序。
; 不要为其他安装程序使用相同的AppId值。
; (生成新的GUID，点击 工具|在IDE中生成GUID。)
AppId={{69C04C06-8471-4A54-AA9E-A270CBF0A6B6}}
AppName=Phantom
AppVersion=1.0.5
VersionInfoVersion=1.0.5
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
PrivilegesRequiredOverridesAllowed=dialog commandline
;允许用户通过UAC对话框提升权限

[Languages]
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\*.exe"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "build\windows\app.so"; DestDir: "{app}\data"; Flags: ignoreversion
Source: "windows\flutter\ephemeral\icudtl.dat"; DestDir: "{app}\data"; Flags: ignoreversion
Source: "build\flutter_assets\*"; DestDir: "{app}\data\flutter_assets"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "libcore\bin\libcore.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist
Source: "windows\flutter\ephemeral\flutter_windows.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist
Source: "build\windows\x64\plugins\screen_retriever\Release\screen_retriever_plugin.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist 
Source: "build\windows\x64\plugins\tray_manager\Release\tray_manager_plugin.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist 
Source: "build\windows\x64\plugins\url_launcher_windows\Release\url_launcher_windows_plugin.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist
Source: "build\windows\x64\plugins\window_manager\Release\window_manager_plugin.dll"; DestDir: "{app}"; Flags: onlyifdoesntexist 

; 注意: 不要在任何共享系统文件上使用"Flags: ignoreversion"

[Icons]
Name: "{autoprograms}\Phantom"; Filename: "{app}\phantom.exe"; IconFilename: "{app}\data\flutter_assets\assets\images\app-logo.ico"
Name: "{autodesktop}\Phantom"; Filename: "{app}\phantom.exe"; IconFilename: "{app}\data\flutter_assets\assets\images\app-logo.ico"; Tasks: desktopicon

; [Run]
; Filename: "{app}\phantom.exe"; Description: "{cm:LaunchProgram,Phantom}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{userappdata}\test.vpm.pha"

[Code]
function GetDefaultDirName(Param: String): String;
begin
  if DirExists('D:\') then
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
