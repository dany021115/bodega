# windows-rooms: design

## 1. The helper (`lan/`)

### The split

On Unix the helper starts as root, creates the interface, forks, and the child drops to the user
while keeping the interface's descriptor. Windows has no `fork`, and `tun-rs` doesn't expose the
TAP device's handle. So the descriptor can't be passed on. Instead:

```
app (user) ──stdin/stdout JSON──▶ bodega-lan.exe          (room process, user)
                                    │  iroh, relay, switch, aliases
                                    │  \\.\pipe\bodega-lan: frames + control
                                    ▼
                                  bodega-lan.exe --service (SYSTEM)
                                    │  tun-rs TAP device "Bodega room"
                                    ▼
                                  Windows
```

The service is LN2's parent: it creates the adapter, applies the checked config and routes, and
removes the adapter. The room process is LN2's child: it does the room, and it reads and writes
frames through the pipe instead of a descriptor. Game traffic is small, so passing frames through
a local pipe costs nothing anyone can notice.

### Modules

- **`main.rs`:**
  - `--version`;
  - on Windows, `--service` → `service::run()`;
  - else `helper::run()`.
  - On Windows the binary has `windows_subsystem = "windows"`, so no console window opens when
    the app starts it. Redirected standard input and output still work.
- **`pipe.rs`** (new, every system): the codec of WR3.
  - `encode(kind, bytes) -> Vec<u8>`, and `read_message(reader) -> io::Result<(u8, Vec<u8>)>`
    over any `AsyncRead`.
  - The limit is 1600 bytes, and an unknown kind is an error.
- **`service.rs`** (new):
  - **The handler,** on every system, generic over two things, so it is tested on the Mac and
    Linux with fakes:
    - `trait Adapter`: `recv`, `send`, `configure(address, prefix, mtu)`, `set_metric`,
      `set_private`, `route_alias`, `unroute_alias`, `routed_by_default`. The real one wraps
      `tun_rs::AsyncDevice` and the Windows calls in `platform.rs`.
    - The connection, any `AsyncRead + AsyncWrite`.
  - **The handler's logic is the Unix parent's:**
    - `parse_config` runs once;
    - every later control line goes to `apply_route`, with `allowed()`, `local_networks()`,
      `routed_by_default` and `MAX_ROUTES`;
    - both move from `helper.rs` to a shared place, unchanged.
  - **`cfg(windows)`:**
    - `run()` registers with the SCM through the `windows-service` crate;
    - it serves the pipe with tokio's `named_pipe::ServerOptions`:
      `reject_remote_clients(true)`, `first_pipe_instance(true)`, and a security descriptor
      `D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GRGW;;;IU)`;
    - it holds a one-room flag: a second client gets `{"error":"busy"}` and is closed;
    - on SCM stop it ends the current connection, which drops the device.
- **`helper.rs`:**
  - `setup`, `parent`, `child` and `drop_privileges` become `cfg(unix)`.
  - `serve()` becomes shared. It takes the room's `Iface`, a `control` sink (`FnMut(String)`)
    for what went to the parent's pipe (the config line, then the routes), the interface's name
    and its MAC.
    - Unix: the sink writes lines to the parent's pipe.
    - Windows: `windows_room()` connects to the pipe, reads the service's
      `{"iface","mac"}` or `{"error"}`, and sends kind-1 messages.
  - **On Windows:**
    - there is no capture;
    - the interface is `Aliased<PipeIface>` with no ports filter (WR6);
    - `PipeIface` implements `Iface` over the pipe's two halves, with kind 0.
- **`alias.rs`:** `Aliased.ports` becomes `Option<…>`. `None` lets any UDP port through to an
  alias, on Windows. `Table::outbound` takes `Option<&HashSet<u16>>`.
- **`capture.rs`:** `open()` and `Capture` are `cfg(unix)`. `keep`, `rewrite` and `Guarded` stay
  shared: they are pure, and their tests run everywhere.
- **`platform.rs`:**
  - **Unix:** `lock()` and the Mac and Linux modules, behind `cfg(unix)`.
  - **`cfg(windows)`:**
    - `create()`: `DeviceBuilder::new().name("Bodega room").layer(Layer::L2).enable(true)`, tried again
      while Windows does not find the adapter it just made (error 2). The MTU comes with the config.
      `tun-rs` reuses an adapter of that name, and with `persist` off removes it on drop.
    - `set_private(index)`: one `powershell.exe`, in a thread, that tries every second to set
      Private until it can, the adapter goes, or 10 minutes pass.
    - `route_alias` / `unroute_alias`: `route ADD|DELETE <alias> MASK 255.255.255.255 <via> IF <n>`.
    - `routed_by_default(alias)`: `GetBestRoute2` through `windows-sys`. True when the best
      route's `DestinationPrefix.PrefixLength` is 0 or 1. The prefix test is a pure function,
      tested everywhere.
    - No leftovers, lock, default interface or broadcast route: the service and the metric take
      their place.
- **`subnet.rs`:** `local_interfaces()` gets a `cfg(windows)` body from `GetAdaptersAddresses`
  (`windows-sys`): IPv4 address, mask from the prefix length, and "broadcasts" true for an
  Ethernet or Wi-Fi adapter. The rest of the module is shared.

### Dependencies (Windows only, `[target.'cfg(windows)'.dependencies]`)

- `windows-service` (MIT OR Apache-2.0);
- `windows-sys` (MIT OR Apache-2.0), already in the tree through `tun-rs`, with the IP Helper
  and security features;
- tokio's `net` feature, for named pipes.

`tun-rs` keeps only its `async` feature. `lan/tests/licenses.rs` gains a check that the resolved
`tun-rs` features never include `wintun-embed`.

## 2. Engine (`packages/engine`)

- `bodegaHome(env)`: on Windows, it returns `%LOCALAPPDATA%\Bodega` (created) before anything
  else, and never reaches `hostPlatform`.
- `lan.dart`:
  - `lanShippedPath`: `bodega-lan.exe` on Windows.
  - `lanInstalledPath`: on Windows, `lanShippedPath`. The app starts the shipped file, and the
    service is what is "installed".
  - `lanInstalled()`: on Windows, `sc.exe query BodegaLan` exits 0.
  - `lanInstall` and `lanUninstall`: on Windows, a `StateError("Install Bodega again")`. The app
    never calls them there.
  - `LanRoom.open`/`join`: on Windows the ports function is `() => {}`, so `lanPorts`, which
    reads `hostPlatform`, is never called.
  - Each of these takes a `bool? windows` defaulting to `Platform.isWindows`, for tests.
- **Updates (WR8), found in apply:** the update repository checks the installer with
  `sha256Of` and the sums' signature with `verifySignature`, and both read `hostPlatform`
  (`shasum`/`sha256sum` and `openssl`, which Windows lacks). On Windows:
  - `sha256Of` runs `certutil -hashfile <file> SHA256`, built into Windows, and reads its
    second line;
  - `verifySignature` checks the ECDSA P-256 signature in Dart (`p256.dart`, `p256Verify`): a
    public key and a public signature, so plain `BigInt` arithmetic, with no new dependency.
    `test/p256_test.dart` checks it against signatures made by `openssl`, and that a changed
    file, signature or key is refused.

## 3. App (`apps/bodega`)

- `flutter create --platforms=windows --org <the existing org> .` makes `windows/`.
  - The window title is "Bodega", with the icon from `assets`.
  - `windows/runner/main.cpp` stays as generated, apart from the title and size.
- **`main.dart`:** `Platform.isWindows` picks `RoomsApp` instead of `BodegaApp`.
  - `RoomsApp` provides `LanBloc`, `LocaleBloc`, `ThemeBloc` and `UpdateBloc`, and a router with
    a single route, `/lan`.
  - Its shell is a plain scaffold: the update notice (the widget the shell already uses), the
    page, and a small bar with `LanguageMenu` and the theme toggle.
  - `main.dart` is outside the layers `check_layers.sh` checks. Nothing in `app/` asks the
    platform.
- **Domain:** the room state gets `reinstall` (bool), true on Windows. The repository sets it
  from `Platform.isWindows`, in `data/`.
  - The page shows the not-installed paragraph and the "Download Bodega" button when
    `!installed && reinstall`. The button opens the website's `#download`.
  - The intro text on Windows comes from a different ARB key, `lanIntroWindows`, chosen with the
    same flag.
- **New ARB keys,** in English and Spanish: `lanReinstallBody`, `lanReinstallButton`,
  `lanIntroWindows`.
- **`update_repository_impl.dart`:**
  - `windows` → `('Bodega-$version-windows-setup.exe', 'SHA256SUMS-windows')`.
  - `prepare()` on Windows returns `(file, ['/SILENT'])`, and `install` starts it detached as
    today, then the app quits.

## 4. The installer (`packaging/windows/bodega.iss`, Inno Setup 6)

- **Setup:**
  - `PrivilegesRequired=admin`;
  - `DefaultDirName={autopf}\Bodega`;
  - `ArchitecturesAllowed=x64compatible`, `ArchitecturesInstallIn64BitMode=x64compatible`;
  - `MinVersion=10.0`;
  - `CloseApplications=yes`;
  - `OutputBaseFilename=Bodega-{#Version}-windows-setup`.
- **`[Files]`:** the Flutter release folder and `bodega-lan.exe`.
- **`[Code]`:**
  - **`PrepareToInstall`:** `net stop BodegaLan` (which waits), ignoring the result. Then, on
    every install and update (190 KB; `pnputil` keeps one copy, and `/enum-drivers` doesn't
    print hardware ids on every Windows 10):
    - `DownloadTemporaryFile` with the pinned SHA-256; Inno checks it, and a wrong file fails;
    - the size is checked too;
    - `tar.exe -xf`, built into Windows 10 and 11;
    - `pnputil /add-driver <dir>\dist.win10\amd64\OemVista.inf`, into the driver store only:
      tun-rs creates the adapter from there. 0 and 3010 (restart wanted) are success.
    - T1's pin: 189,720 bytes, SHA-256
      `36e2609b7ceefedcb978ce5c48caf9e0e5af83423717c4e2e3c1d7ebca8f62a5`.
    - Any failure returns a plain message, and the install stops.
- **`[Run]`, each `runhidden`:**
  - `netsh advfirewall firewall add rule name="Bodega rooms" dir=in action=allow program="{app}\bodega-lan.exe" enable=yes profile=any`,
    after deleting a rule of that name;
  - `sc create BodegaLan binPath= "\"{app}\bodega-lan.exe\" --service" start= auto obj= LocalSystem DisplayName= "Bodega rooms"`,
    or `sc config` when it exists;
  - `sc failure BodegaLan reset= 0 actions= restart/5000`;
  - `sc start BodegaLan`;
  - Bodega itself: `postinstall nowait runasoriginaluser`, also in silent mode, which is how an
    update reopens it. `/LAUNCH=0` leaves it closed, for the CI's install check.
- **`[UninstallRun]`:** `net stop`, `sc delete`, then deleting the firewall rule.
- **Languages:** Inno's own English and Spanish. The few messages of `[Code]` (a failed driver
  download or install) are English only: the repo keeps Spanish to the app's and the site's
  translation files.

- **ARM64 (2026-12-23):** one installer, so its name has no architecture. `IsArm64` picks the
  helper (`aarch64-pc-windows-msvc`) and the driver's folder (`arm64`). `x64compatible` already
  means x64, or Windows 11 on ARM64.
- **Visual C++'s runtime** is linked inside: `crt-static` in `lan/.cargo/config.toml`, and
  `CMAKE_MSVC_RUNTIME_LIBRARY` in `apps/bodega/windows/CMakeLists.txt`. CMake heeds it only with
  policy CMP0091 set before `project()`, and by default for the plugins. Its DLLs are not shipped.

## 5. CI

- **ARM64:** `test.yml` and the install check also run on `windows-11-arm`. The install check is
  its own job, over the artifact that `build` made.

- **`test.yml`:** the `lan` matrix adds `windows-2025`.
- **`release-windows.yml`,** by hand (`workflow_dispatch`), and on pull requests that change
  `packaging/windows/`, `apps/bodega/windows/` or the workflow itself. Found in verify: GitHub
  dispatches only workflows that are on the default branch, so a new one can't be run by hand
  from its own branch before it is merged:
  - **`build`** (`windows-2025`, any ref):
    - `subosito/flutter-action` 3.47.x;
    - `dart run build_runner build`;
    - `flutter build windows --release`;
    - `cargo build --release --locked` in `lan/`;
    - Inno Setup through `choco install innosetup` if `iscc` is missing;
    - `iscc /DVersion=<pubspec version>`;
    - then the check:
      - install with `/VERYSILENT /SUPPRESSMSGBOXES`;
      - `sc query BodegaLan` says RUNNING;
      - `netsh advfirewall firewall show rule name="Bodega rooms"`;
      - `& "$env:ProgramFiles\Bodega\bodega-lan.exe" --version` equals the version. The binary
        has the Windows subsystem, so its output is redirected to a file and read from there;
    - upload the installer as an artifact.
  - **`release`** (`ubuntu-24.04`), only when the ref is a version tag, with the same checks as
    `release-linux.yml`'s `check` job:
    - download the artifact;
    - write `SHA256SUMS-windows`;
    - sign it with `RELEASE_SIGNING_KEY` (the step from `release-linux.yml`);
    - attest;
    - upload to the release. Not to `bodega-releases`: that bridge is for Mac installs up to
      1.4.1, and no Windows install ever looked there.

## 6. Risks and measurements (the user's, on a Windows PC)

- **Does `pnputil` add the OpenVPN driver silently?** Or does Windows still ask "Would you like to
  install this device software?" If it asks, that is one more click at install time, and the docs
  say so.
- **Does metric 1 send a game's 255.255.255.255 out of the room when Wi-Fi is up?** This is
  WR5's user check. If it doesn't, the fallback is a 255.255.255.255/32 route through the room's
  adapter, as on Linux, measured before changing the spec.
- **Does `Set-NetConnectionProfile` find the room's network within 10 s?**
- **SmartScreen and antivirus warnings** on an unsigned installer.
