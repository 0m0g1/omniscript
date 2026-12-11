; tools/tools\installer/omniscript.iss  -  Inno Setup 6 script for OmniScript (Windows x64)
;
; Build:  .\build-installer.ps1 -Version 0.1.0      (from the repo root)
;   or:   ISCC.exe /DAppVersion=0.1.0 tools/tools\installer\omniscript.iss
;
; Input:  bin\Release-windows-x86_64   (the folder `make config=release` produces)
; Output: dist\OmniScript-<version>-windows-x64-setup.exe

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#define BuildDir "..\..\bin\Release-windows-x86_64"

[Setup]
; Never change AppId: it is how upgrades and the uninstaller find an existing install.
AppId={{AF8321F1-3994-41CA-8C66-3BA7A0BCC847}
AppName=OmniScript
AppVersion={#AppVersion}
AppPublisher=0m0g1
AppPublisherURL=https://github.com/0m0g1/omniscript
AppSupportURL=https://github.com/0m0g1/omniscript/issues
AppUpdatesURL=https://github.com/0m0g1/omniscript/releases
DefaultDirName={autopf}\OmniScript
DefaultGroupName=OmniScript
DisableProgramGroupPage=yes
LicenseFile=..\..\LICENSE
OutputDir=..\..\dist
OutputBaseFilename=OmniScript-{#AppVersion}-windows-x64-setup
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
; Per-user install by default (no admin prompt, folder stays writable, which matters because the
; engine downloads the JDK / Android SDK into its own folder on demand). The user can choose
; "all users" in the dialog.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ChangesEnvironment=yes
UninstallDisplayName=OmniScript {#AppVersion}
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "addtopath"; Description: "Add OmniScript to PATH (so the `os` command works in any terminal)"; GroupDescription: "Command line:"

[Files]
; Everything the build produced, except debug files and engine-downloaded toolchains (those are
; fetched on demand and must not be shipped).
Source: "{#BuildDir}\*"; DestDir: "{app}"; \
  Excludes: "*.pdb,*.ilk,*.exp,dependencies\toolchain\*"; \
  Flags: recursesubdirs createallsubdirs ignoreversion
; `os` command: a tiny shim that starts Osengine.exe from the same folder.
Source: "os.cmd"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\OmniScript documentation"; Filename: "{app}\docs"
Name: "{group}\README"; Filename: "{app}\README.md"
Name: "{group}\Uninstall OmniScript"; Filename: "{uninstallexe}"

[Registry]
; Add {app} to PATH. Per-user installs edit HKCU, all-users installs edit HKLM.
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "Path"; \
  ValueData: "{olddata};{app}"; \
  Check: (not IsAdminInstallMode) and NeedsAddPath(); Tasks: addtopath
Root: HKLM; Subkey: "SYSTEM\CurrentControlSet\Control\Session Manager\Environment"; \
  ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}"; \
  Check: IsAdminInstallMode and NeedsAddPath(); Tasks: addtopath

[Code]
function PathRoot(): Integer;
begin
  if IsAdminInstallMode then Result := HKLM else Result := HKCU;
end;

function PathKey(): string;
begin
  if IsAdminInstallMode then
    Result := 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
  else
    Result := 'Environment';
end;

// True when {app} is not already in PATH (avoids duplicates on reinstall or upgrade).
function NeedsAddPath(): Boolean;
var
  OrigPath: string;
begin
  if not RegQueryStringValue(PathRoot(), PathKey(), 'Path', OrigPath) then
  begin
    Result := True;
    exit;
  end;
  Result := Pos(';' + Lowercase(ExpandConstant('{app}')) + ';',
                ';' + Lowercase(OrigPath) + ';') = 0;
end;

// Remove {app} from PATH on uninstall.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  OrigPath, Dir: string;
  P: Integer;
begin
  if CurUninstallStep <> usPostUninstall then exit;
  if not RegQueryStringValue(PathRoot(), PathKey(), 'Path', OrigPath) then exit;
  Dir := ExpandConstant('{app}');
  OrigPath := ';' + OrigPath + ';';
  P := Pos(';' + Lowercase(Dir) + ';', Lowercase(OrigPath));
  if P = 0 then exit;
  Delete(OrigPath, P, Length(Dir) + 1);
  // strip the sentinel semicolons added above
  if Copy(OrigPath, 1, 1) = ';' then Delete(OrigPath, 1, 1);
  if Copy(OrigPath, Length(OrigPath), 1) = ';' then Delete(OrigPath, Length(OrigPath), 1);
  RegWriteExpandStringValue(PathRoot(), PathKey(), 'Path', OrigPath);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('addtopath') then
    MsgBox('OmniScript was added to PATH. Open a NEW terminal window, then run:' + #13#10 +
           '    os --version', mbInformation, MB_OK);
end;
