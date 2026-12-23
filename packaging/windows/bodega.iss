; Bodega for Windows: only the rooms (windows-rooms WR2). Inno Setup 6.1 or newer.
; Built by .github/workflows/release-windows.yml:
;   iscc /DVersion=<X.Y.Z> packaging\windows\bodega.iss
; after `flutter build windows --release` and, in lan\, `cargo build --release --locked` for
; x86_64-pc-windows-msvc and aarch64-pc-windows-msvc.
;
; One installer for x64 and for Windows 11 on ARM: there the app runs under Windows' x64
; emulation, and the helper and the driver are ARM64, as a driver must be.
;
; It installs the app and bodega-lan.exe, OpenVPN's TAP driver (downloaded from OpenVPN's
; release and checked against its pinned size and SHA-256; never stored in the repo or here),
; the rooms' service (`bodega-lan.exe --service`, as SYSTEM) and a firewall rule for the
; helper. The uninstaller removes the service and the rule, and leaves the driver, which
; other VPNs may share.

#ifndef Version
  #error Pass the version: iscc /DVersion=X.Y.Z
#endif

#define Root "..\.."

[Setup]
AppId={{8A962C04-906A-4931-871F-19DB4C95BEA9}
AppName=Bodega
AppVersion={#Version}
AppVerName=Bodega {#Version}
AppPublisher=Bodega
AppPublisherURL=https://github.com/dany021115/bodega
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Bodega
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
; An update: the running app, and anything else holding the files, is closed first; the
; [Run] entry below opens the app again.
CloseApplications=yes
RestartApplications=no
SetupIconFile={#Root}\apps\bodega\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\bodega.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
OutputDir={#Root}\dist
OutputBaseFilename=Bodega-{#Version}-windows-setup

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Files]
Source: "{#Root}\apps\bodega\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Root}\lan\target\x86_64-pc-windows-msvc\release\bodega-lan.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: not IsArm64
Source: "{#Root}\lan\target\aarch64-pc-windows-msvc\release\bodega-lan.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: IsArm64

[Icons]
Name: "{autoprograms}\Bodega"; Filename: "{app}\bodega.exe"

[Run]
; Rooms connect players directly when they can: the helper may take incoming UDP.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Bodega rooms"""; Flags: runhidden
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Bodega rooms"" dir=in action=allow program=""{app}\bodega-lan.exe"" enable=yes profile=any"; Flags: runhidden
; Made on the first install; an update finds it there, and the config sets its path again.
Filename: "{sys}\sc.exe"; Parameters: "create BodegaLan binPath= ""\""{app}\bodega-lan.exe\"" --service"" start= auto obj= LocalSystem DisplayName= ""Bodega rooms"""; Flags: runhidden
Filename: "{sys}\sc.exe"; Parameters: "config BodegaLan binPath= ""\""{app}\bodega-lan.exe\"" --service"" start= auto"; Flags: runhidden
Filename: "{sys}\sc.exe"; Parameters: "failure BodegaLan reset= 0 actions= restart/5000"; Flags: runhidden
Filename: "{sys}\sc.exe"; Parameters: "start BodegaLan"; Flags: runhidden
; Also after a silent install, which is how an update opens the new version (WR8). /LAUNCH=0
; leaves it closed: the release build's install check.
Filename: "{app}\bodega.exe"; Description: "{cm:LaunchProgram,Bodega}"; Flags: postinstall nowait runasoriginaluser; Check: Launch

[UninstallRun]
; `net stop` waits for the service to stop, so its file can go.
Filename: "{sys}\net.exe"; Parameters: "stop BodegaLan"; Flags: runhidden; RunOnceId: "StopService"
Filename: "{sys}\sc.exe"; Parameters: "delete BodegaLan"; Flags: runhidden; RunOnceId: "DeleteService"
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Bodega rooms"""; Flags: runhidden; RunOnceId: "DeleteRule"

[Code]
const
  // OpenVPN's tap-windows6 9.27.0 (windows-rooms T1). tun-rs's L2 adapter needs it.
  DriverUrl = 'https://github.com/OpenVPN/tap-windows6/releases/download/9.27.0/dist.win10.zip';
  DriverSha256 = '36e2609b7ceefedcb978ce5c48caf9e0e5af83423717c4e2e3c1d7ebca8f62a5';
  DriverSize = 189720;

function Launch: Boolean;
begin
  Result := ExpandConstant('{param:LAUNCH|1}') <> '0';
end;

function RunHidden(const Exe, Params: String): Integer;
var
  Code: Integer;
begin
  if not Exec(ExpandConstant(Exe), Params, '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Result := Code;
end;

// Stops the service, then puts the driver in Windows' driver store, where tun-rs finds it.
// Any failure stops the install with a plain message.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Dir, Arch: String;
  Code: Integer;
begin
  Result := '';
  // An update: the service lets go of its file, and of any room.
  RunHidden('{sys}\net.exe', 'stop BodegaLan');
  // ponytail: downloaded on every install and update (190 KB); pnputil keeps one copy.
  try
    if DownloadTemporaryFile(DriverUrl, 'tap-windows6.zip', DriverSha256, nil) <> DriverSize then
      Result := 'The network driver that Bodega downloaded has the wrong size.';
  except
    Result := 'Bodega could not download its network driver: ' + GetExceptionMessage;
  end;
  if Result <> '' then
    Exit;
  Dir := ExpandConstant('{tmp}\tap-windows6');
  ForceDirectories(Dir);
  Code := RunHidden('{sys}\tar.exe', '-xf "' + ExpandConstant('{tmp}\tap-windows6.zip') + '" -C "' + Dir + '"');
  if Code <> 0 then
  begin
    Result := Format('Bodega could not unpack its network driver (tar %d).', [Code]);
    Exit;
  end;
  if IsArm64 then
    Arch := 'arm64'
  else
    Arch := 'amd64';
  Code := RunHidden('{sys}\pnputil.exe', '/add-driver "' + Dir + '\dist.win10\' + Arch + '\OemVista.inf"');
  // 3010: added, and Windows wants a restart.
  if (Code <> 0) and (Code <> 3010) then
    Result := Format('Bodega could not install its network driver (pnputil %d).', [Code]);
end;
