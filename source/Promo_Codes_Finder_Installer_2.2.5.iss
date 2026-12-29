; Inno Setup Script — Promo Codes Finder 2.2.5
; Kompilacja: kliknij prawym -> Compile (lub uruchom Zbuduj_EXE_i_Instalator.bat)

#define MyAppName "Promo Codes Finder"
#define MyAppVersion "2.2.5"
#define MyAppPublisher "Promo Codes Finder"
#define MyAppExeName "Promo Codes Finder 2.2.5.exe"

[Setup]
AppId={{C4A81E92-7B3F-4F21-9A63-5E8120B4D719}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=Output
OutputBaseFilename=Promo_Codes_Finder_Setup_{#MyAppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
UninstallDisplayIcon={app}\{#MyAppExeName}

[Languages]
Name: "polish"; MessagesFile: "compiler:Languages\Polish.isl"

[Tasks]
Name: "desktopicon"; Description: "Utwórz skrót na pulpicie"; GroupDescription: "Dodatkowe zadania:"
Name: "autostart"; Description: "Uruchamiaj w tle przy starcie Windows (/tray)"; GroupDescription: "Dodatkowe zadania:"; Flags: unchecked

[Files]
Source: "build\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Odinstaluj {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon
Name: "{userstartup}\Promo_Codes_Finder"; Filename: "{app}\{#MyAppExeName}"; Parameters: "/tray"; Tasks: autostart

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Uruchom {#MyAppName}"; Flags: nowait postinstall skipifsilent

[InstallDelete]
Type: files; Name: "{app}\.pcf_core.ahk"
Type: files; Name: "{app}\Ustaw_Folder_Update.bat"
Type: files; Name: "{app}\Odinstaluj_Promo_Codes_Finder.bat"
Type: files; Name: "{app}\Promo Codes Finder *.ahk"
Type: files; Name: "{app}\Promo Codes Finder *.exe"
Type: files; Name: "{localappdata}\Promo Codes Finder\.pcf_core.ahk"
Type: files; Name: "{userdesktop}\.pcf_core.ahk"
Type: files; Name: "{localappdata}\Promo Codes Finder\Promo Codes Finder *.ahk"

[Registry]
Root: HKCU; Subkey: "Software\Promo_Codes_Finder"; ValueType: dword; ValueName: "Autostart"; ValueData: "1"; Tasks: autostart
Root: HKCU; Subkey: "Software\Promo_Codes_Finder"; ValueType: dword; ValueName: "Autostart"; ValueData: "0"; Tasks: not autostart
Root: HKCU; Subkey: "Software\Promo_Codes_Finder"; Flags: dontcreatekey uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Promo_Codes_Finder"; Flags: dontcreatekey uninsdeletevalue

[UninstallDelete]
Type: files; Name: "{userstartup}\Promo_Codes_Finder.lnk"
Type: files; Name: "{app}\.pcf_core.ahk"
Type: files; Name: "{app}\Promo Codes Finder *.ahk"
Type: files; Name: "{app}\promo_codes_finder.ico"
Type: dirifempty; Name: "{app}"
Type: files; Name: "{localappdata}\Promo Codes Finder\Promo Codes Finder *.exe"
Type: files; Name: "{localappdata}\Promo Codes Finder\Promo Codes Finder *.ahk"
Type: files; Name: "{localappdata}\Promo Codes Finder\.pcf_core.ahk"
Type: files; Name: "{userdesktop}\.pcf_core.ahk"
Type: files; Name: "{localappdata}\Promo Codes Finder\promo_codes_finder.ico"
Type: dirifempty; Name: "{localappdata}\Promo Codes Finder"

[Code]
procedure ZamknijProcesyPromoCodesFinder();
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/F /FI "WINDOWTITLE eq Promo Codes Finder*"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('powershell.exe',
    '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command "Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { (($_.Name -match ''^(Promo Codes Finder|AutoHotkey).*\.exe$'' -and $_.CommandLine -match ''Promo Codes Finder|\.pcf_core\.ahk'') -or ($_.CommandLine -match ''PCF_(?:Verify|Harvest)_'')) -and $_.ProcessId -ne $PID } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  ZamknijProcesyPromoCodesFinder();
  Result := '';
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ResultCode: Integer;
begin
  if CurUninstallStep = usUninstall then
  begin
    ZamknijProcesyPromoCodesFinder();
    Exec('powershell.exe',
      '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter ''PCF_*'' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter ''Promo_Codes_Finder_Update_*'' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;
end;
