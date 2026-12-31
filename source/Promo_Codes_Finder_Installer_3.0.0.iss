 Inno Setup Script — Promo Codes Finder 3.0.0
; Kompilacja: kliknij prawym -> Compile (lub uruchom Zbuduj_EXE_i_Instalator.bat)

#define MyAppName "Promo Codes Finder"
#define MyAppVersion "3.0.0"
#define MyAppPublisher "Promo Codes Finder"
#define MyAppExeName "Promo Codes Finder 3.0.0.exe"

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
Source: "promo_codes_finder.ico"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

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
Type: filesandordirs; Name: "{localappdata}\Promo Codes Finder\Reports"
Type: dirifempty; Name: "{localappdata}\Promo Codes Finder"

[Code]
procedure ZamknijProcesyPromoCodesFinder();
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/F /FI "WINDOWTITLE eq Promo Codes Finder*"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(400);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  ZamknijProcesyPromoCodesFinder();
  Result := '';
end;

procedure UsunKatalogiTmpPoMaski(const Mask: String);
var
  FindRec: TFindRec;
  TmpDir: String;
begin
  TmpDir := RemoveBackslashUnlessRoot(GetTempDir());
  if FindFirst(TmpDir + '\' + Mask, FindRec) then
  begin
    try
      repeat
        if ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
           (FindRec.Name <> '.') and (FindRec.Name <> '..') then
          DelTree(TmpDir + '\' + FindRec.Name, True, True, True);
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    ZamknijProcesyPromoCodesFinder();
    UsunKatalogiTmpPoMaski('PCF_*');
    UsunKatalogiTmpPoMaski('Promo_Codes_Finder_Update_*');
  end;
end;
