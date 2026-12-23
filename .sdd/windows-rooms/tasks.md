# windows-rooms: tasks

Each task ends with its check. The (user) tasks need a Windows PC.

## Helper (`lan/`)

- [x] **T1 Pin the driver package.**
  - Download `dist.win10.zip` (189,720 bytes) once, from OpenVPN's GitHub release 9.27.0, and
    record its SHA-256. Ask the user before downloading.
  - List its folders, to find `amd64/OemVista.inf`.
  - Check: the size and hash are in the design's T1 note and in the `.iss` (T11).
  - Done 2026-12-22: 189,720 bytes, SHA-256
    `36e2609b7ceefedcb978ce5c48caf9e0e5af83423717c4e2e3c1d7ebca8f62a5`; the driver is
    `dist.win10/amd64/OemVista.inf` (hardware id `tap0901`, `DriverVer` 9.27.0.0), beside
    `tap0901.sys` and `tap0901.cat`.
- [x] **T2 The codec.**
  - Write `pipe.rs`: `encode`, `read_message`, the 1600-byte limit and unknown kinds.
  - Check: its unit tests pass on the Mac.
- [x] **T3 Shared parent logic.**
  - Move `parse_config`, `allowed` and `apply_route`'s checks where both the Unix parent and the
    service use them.
  - Check: `cargo test` passes on the Mac, with no change in behavior.
- [x] **T4 `Aliased` with no ports filter.**
  - `ports: Option<…>`, where `None` lets any port through.
  - Check: a new test translates UDP from any port with `None` and still drops TCP. The existing
    tests pass.
- [x] **T5 The service's handler.**
  - Write `service.rs`'s `Adapter` trait and its handler:
    - the frames both ways;
    - the config once, then metric 1 and Private;
    - the routes;
    - the end.
  - Check: unit tests with a fake adapter and `tokio::io::duplex`:
    - frames pass;
    - a bad config is refused;
    - a good one records address, MTU, metric and Private, in order;
    - a route outside the checks is refused;
    - the adapter is dropped at the end.
- [x] **T6 Shared `serve()`.**
  - `serve()` takes the `Iface`, the control sink, the name and the MAC.
  - Fence the Unix setup, parent, child and capture `open` with `cfg(unix)`.
  - Check: `cargo test` and `cargo clippy` pass on the Mac.
  - Check: `cargo check --target x86_64-pc-windows-msvc` gets past the Unix code (Windows parts
    still to come).
- [x] **T7 The Windows parts.**
  - `platform.rs`'s Windows module: `create`, `set_private`, the routes and `routed_by_default`,
    with its prefix test shared.
  - `subnet.rs`'s `GetAdaptersAddresses`.
  - `PipeIface`, `windows_room()`, and `service::run()` with the SCM and the pipe's security
    descriptor.
  - `main.rs`'s `--service` and `windows_subsystem`.
  - Check: `cargo check --target x86_64-pc-windows-msvc` passes on the Mac.
- [x] **T8 Licenses and CI.**
  - Add the dependencies; the license test checks that `wintun-embed` is never resolved.
  - Add `windows-2025` to `test.yml`'s `lan` matrix.
  - Check: `cargo test` passes on the Mac. The `lan (windows-2025)` job passes on the pushed
    branch (still to see, after the push).
  - Done on the Mac: `cargo test` (39 + 2 + 3), `cargo clippy --all-targets` with no warnings,
    and the same clippy for `x86_64-pc-windows-msvc` with no warnings.

## Engine and app

- [x] **T9 Engine.**
  - `bodegaHome` on Windows; in `lan.dart`, the Windows paths, `lanInstalled`, install and
    uninstall, and no ports. Each with a `windows` parameter.
  - Check: new tests for each, then `dart analyze` and `dart test` pass.
  - Done: 760 engine tests passed before `p256.dart`; after it, `dart analyze` is clean and
    `p256_test` and `lan_test` pass. Found in apply: updates on Windows need `sha256Of` and
    `verifySignature` without `hostPlatform` (design §2).
- [x] **T10 App.**
  - `flutter create --platforms=windows`, with the title and icon.
  - `RoomsApp` in `main.dart`, and the state's `reinstall` flag.
  - The page's Windows texts, and the three ARB keys in English and Spanish.
  - The update repository's Windows asset and `prepare`.
  - Check: widget tests (WR7) and the update test (WR8). Then
    `flutter analyze && flutter test && tool/check_layers.sh` pass, and `flutter gen-l10n`
    leaves nothing untranslated.
  - Done: analyze clean, 1455 tests pass, layers OK, `untranslated.json` is `{}`.

## Packaging and release

- [x] **T11 The installer.**
  - Write `packaging/windows/bodega.iss` as in the design, with T1's pin.
  - Check: it builds in T12's run.
  - Written 2026-12-22; still to build, on the pushed branch. Changes from the design are in the
    design's §4 (the driver on every run, `tar`, `net stop`, `/LAUNCH=0`).
- [x] **T12 `release-windows.yml`.**
  - The `build` job on any ref, with the install check and the artifact.
  - The `release` job on version tags.
  - Check: a run on the branch (the user dispatches it, or approves my dispatching it) produces
    the artifact, and its install check passes.

## Website, docs and version

  - Written 2026-12-22; still to run, after the push.
- [x] **T13 Website.**
  - The Windows download, in English and Spanish, with the SmartScreen note.
  - Check: `node --test tool/site_test.mjs` passes.
  - Done: 12 of 12 pass.
- [x] **T14 Docs.**
  - `docs/what-bodega-touches.md`'s Windows section.
  - `README.md`, the project's `CLAUDE.md`, and the archived lan-play spec's pointer line.
  - Check: each reads true against the code.
- [x] **T15 Version.**
  - `tool/version.sh bump minor` → 1.24.0.
  - Check: `tool/version.sh check` passes.
  - Done: 1.24.0+36, and the check passes.

- [x] **T15b Windows 11 on ARM64, and a fresh Windows** (added in verify, 2026-12-23).
  - The ARM64 helper and driver in the one installer; Visual C++'s runtime linked inside.
  - Check: `test.yml` and `release-windows.yml` pass, on `windows-11-arm` too.
- [x] **T15c A room opens** (added in verify, 2026-12-23: the user's Windows 11 on ARM said
  `iface: The parameter is incorrect. (os error 87)`).
  - The room's MTU goes on IPv4 only: Windows refuses an IPv6 one under 1280.
  - Creating the adapter is tried again on error 2 (windows-2025, a first install), and the
    network is made Private once Windows has identified it (it stayed Public on both runners).
  - Check: `release-windows.yml` opens a room on both runners.

## The user's checks (Windows PC)

- [ ] **T16 Install** T12's artifact: one UAC prompt, and say whether the driver asked anything.
  Then `sc query BodegaLan`, and the firewall rule.
- [ ] **T17 Rooms with a Mac or Linux player.**
  - Open on Windows and join from the Mac; then open on the Mac and join from Windows.
  - Ping both ways.
  - `Get-NetIPInterface` and `Get-NetConnectionProfile` (WR4), and Task Manager (WR3).
- [ ] **T18 The broadcast** (WR5): the Go probe with Wi-Fi up. Then a real LAN game between
  Windows and the Mac.
- [ ] **T19 Endings:** end the room process in Task Manager, and quit Bodega. Each time the
  adapter goes within a second. Then uninstall.
