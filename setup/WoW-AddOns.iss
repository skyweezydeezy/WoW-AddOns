; Windows setup wizard for the WoW AddOns family: Wayflare, RealmPulse, Coinwise and Packwise.
; Built by .github/workflows/bundle.yml with Inno Setup 6. To build by hand:
;   python scripts/stage_setup.py ../Wayflare ../RealmPulse ../Coinwise ../Packwise
;   iscc /DAppVersion=dev /DQdbVersion=x.y.z /DQdbUrl=... /DQdbSha256=... setup\WoW-AddOns.iss
; QuestieDB is never shipped inside the setup. It is downloaded from its official
; Forever release and checked against the SHA-256 digest GitHub published for it.

#ifndef AppVersion
  #define AppVersion "dev"
#endif
#ifndef QdbVersion
  #error Pass /DQdbVersion, /DQdbUrl and /DQdbSha256 (see scripts/questiedb_release.py)
#endif

[Setup]
AppId={{6C3E1B7A-4F0D-4E8B-9A57-2D1F0C9B7E31}
AppName=WoW AddOns by SWD
AppVersion={#AppVersion}
AppPublisher=SWD
AppPublisherURL=https://github.com/skyweezydeezy/WoW-AddOns
VersionInfoDescription=Installs Wayflare, RealmPulse, Coinwise and Packwise for WoW Forever
DefaultDirName={code:DefaultForeverDir}
UsePreviousAppDir=yes
DirExistsWarning=no
AppendDefaultDirName=no
DisableProgramGroupPage=yes
DisableReadyMemo=no
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=WoW-AddOns-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
InfoBeforeFile=credits.txt
UninstallDisplayName=WoW AddOns by SWD (Wayflare, RealmPulse, Coinwise, Packwise)

[Messages]
SelectDirLabel3=Choose your WoW Forever game folder. It's the folder named _forever_ inside your World of Warcraft folder.
SelectDirBrowseLabel=Click Next to continue. If this isn't your _forever_ folder, click Browse.

[Types]
Name: "full"; Description: "Everything (recommended)"
Name: "custom"; Description: "Choose addons"; Flags: iscustom

[Components]
Name: "wayflare"; Description: "Wayflare: search NPCs on the World Map"; Types: full
Name: "questiedb"; Description: "QuestieDB for Forever: NPC data for Wayflare (downloaded from its authors)"; Types: full
Name: "realmpulse"; Description: "RealmPulse: a movable latency light"; Types: full
Name: "coinwise"; Description: "Coinwise: decides what to vendor, auction or keep"; Types: full
Name: "packwise"; Description: "Packwise: all your bags in one sorted window"; Types: full

[InstallDelete]
; Replace each selected addon cleanly. Settings live in the WTF folder and are not touched.
Type: filesandordirs; Name: "{app}\Interface\AddOns\Wayflare"; Components: wayflare
Type: filesandordirs; Name: "{app}\Interface\AddOns\RealmPulse"; Components: realmpulse
Type: filesandordirs; Name: "{app}\Interface\AddOns\Coinwise"; Components: coinwise
Type: filesandordirs; Name: "{app}\Interface\AddOns\Packwise"; Components: packwise

[Files]
Source: "..\build\addons\Wayflare\*"; DestDir: "{app}\Interface\AddOns\Wayflare"; Components: wayflare; Flags: recursesubdirs ignoreversion
Source: "..\build\addons\RealmPulse\*"; DestDir: "{app}\Interface\AddOns\RealmPulse"; Components: realmpulse; Flags: recursesubdirs ignoreversion
Source: "..\build\addons\Coinwise\*"; DestDir: "{app}\Interface\AddOns\Coinwise"; Components: coinwise; Flags: recursesubdirs ignoreversion
Source: "..\build\addons\Packwise\*"; DestDir: "{app}\Interface\AddOns\Packwise"; Components: packwise; Flags: recursesubdirs ignoreversion

[Code]
var
  DownloadPage: TDownloadWizardPage;
  QuestieDownloaded: Boolean;

function AddOnsDir(): String;
begin
  Result := ExpandConstant('{app}\Interface\AddOns');
end;

function DefaultForeverDir(Param: String): String;
var
  Path: String;
begin
  Result := ExpandConstant('{commonpf32}\World of Warcraft\_forever_');
  if RegQueryStringValue(HKLM32, 'SOFTWARE\Blizzard Entertainment\World of Warcraft', 'InstallPath', Path) then
  begin
    Path := RemoveBackslash(Path);
    if DirExists(Path + '\_forever_') then
      Result := Path + '\_forever_'
    else if DirExists(ExtractFileDir(Path) + '\_forever_') then
      Result := ExtractFileDir(Path) + '\_forever_';
  end;
end;

function GameIsRunning(): Boolean;
var
  Locator, Service, Found: Variant;
begin
  Result := False;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    { Match the game's own executables exactly. A pattern such as Wow%.exe also matches
      this setup (WoW-AddOns-Setup.exe), so the wizard would always think WoW is open. }
    Found := Service.ExecQuery('SELECT Name FROM Win32_Process WHERE Name = ''Wow.exe'' OR ' +
      'Name = ''WowClassic.exe'' OR Name = ''WowClassicT.exe'' OR Name = ''WowClassicB.exe'' OR ' +
      'Name = ''WowForever.exe'' OR Name = ''WowT.exe'' OR Name = ''WowB.exe''');
    Result := Found.Count > 0;
  except
    Result := False;
  end;
end;

function OnDownloadProgress(const Url, FileName: String; const Progress, ProgressMax: Int64): Boolean;
begin
  Result := True;
end;

procedure InitializeWizard;
begin
  DownloadPage := CreateDownloadPage('Downloading QuestieDB',
    'Getting QuestieDB {#QdbVersion} for Forever from its official release.', @OnDownloadProgress);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = wpSelectDir then
  begin
    if CompareText(ExtractFileName(RemoveBackslash(WizardDirValue)), '_forever_') <> 0 then
      Result := MsgBox('This folder is not named _forever_. AddOns for WoW Forever go in the _forever_ folder.' + #13#10#13#10 +
        'Install here anyway?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
  end
  else if (CurPageID = wpReady) and WizardIsComponentSelected('questiedb') then
  begin
    DownloadPage.Clear;
    DownloadPage.Add('{#QdbUrl}', 'QuestieDB.zip', '{#QdbSha256}');
    DownloadPage.Show;
    try
      try
        DownloadPage.Download;
        QuestieDownloaded := True;
      except
        QuestieDownloaded := False;
        Result := MsgBox('QuestieDB could not be downloaded or failed its SHA-256 check:' + #13#10 +
          GetExceptionMessage + #13#10#13#10 +
          'Continue without QuestieDB? Wayflare will load but cannot search NPCs until QuestieDB is installed.',
          mbError, MB_YESNO) = IDYES;
      end;
    finally
      DownloadPage.Hide;
    end;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if GameIsRunning() then
    Result := 'Close World of Warcraft, then click Back and Next to try again.';
end;

function Untar(Zip, Destination: String): Boolean;
var
  Code: Integer;
begin
  ForceDirectories(Destination);
  Result := Exec(ExpandConstant('{sys}\tar.exe'), '-xf "' + Zip + '" -C "' + Destination + '"', '',
    SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);
end;

procedure InstallQuestieDB();
var
  Zip, Check: String;
begin
  Zip := ExpandConstant('{tmp}\QuestieDB.zip');
  Check := ExpandConstant('{tmp}\questiedb-check');
  { Unpack once outside the game folder to make sure it's the package we expect. }
  if not Untar(Zip, Check) or not FileExists(Check + '\QuestieDB\QuestieDB_Forever.toc') then
  begin
    MsgBox('The QuestieDB download was not in the expected format, so it was not installed.', mbError, MB_OK);
    Exit;
  end;
  DelTree(AddOnsDir + '\QuestieDB', True, True, True);
  if not Untar(Zip, AddOnsDir) then
    MsgBox('QuestieDB could not be unpacked into ' + AddOnsDir + '.', mbError, MB_OK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and QuestieDownloaded then
    InstallQuestieDB();
end;
