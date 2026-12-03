# readme-onboarding: verify (2026-12-03)

Branch `docs/readme-onboarding`, from `feat/switch-setup` (b511781). Nothing is committed.

## Result

| Req | Status | Evidence |
|---|---|---|
| RO1 Plain intro | Met | First paragraph: no jargon. Old Linux sentence: 0 hits. Kron4ek's Wine 11.21 at line 12; "no fps or battery" at line 15. Matches `assets.json` (wine 11.21, dxvk 3.1.1). |
| RO2 Start here | Met, spec amended | First `##` is `## Start here`. It names Open Anyway, About This Mac, Rosetta, Popular, New bottle and Add app. The spec said "Catalog", but the app has no sidebar entry for it, so the spec now follows the app's path. |
| RO3 Which engine | Met after a fix in verify, spec amended | The table matches `platform_mac.dart`'s default pick and `backendFits`, and Mach9's `wine`/`dxmt`/`mtld3d` with `auto`. Fixed: "Bodega reads the `.exe` and picks" held only for the Rosetta engine; on Mach9, Mach9 picks. |
| RO4 Mach9 text | Met after a fix in verify, spec amended | Old phrase: 0 hits. Each claim matches `mach9.dart`: latest release, min 0.4.0, digest, team signature, probe. Fixed: offline, Bodega compares with its saved answer; it does not simply take the app. |
| RO5 Updates text | Met | Once per start (release builds), Check now, Not now / Update, `SHA256SUMS-macos`/`-linux`, `pacman`/`apt` command. |
| RO6 Switch text | Met after a fix in verify | Replace without backup; poll only while the page is open and the keys are missing; nothing copied without a click. Fixed: "Downloads and its subfolders" became "the folders right inside it", as `findSwitchKeys` goes one level. Greps empty; link guard passes. |
| RO7 README touches | Met | Every network call site is listed below. The calls made on their own are all GitHub: the update check, Mach9's daily check, and the anti-cheat list. |
| RO8 Full list | Met after a fix in verify | The docs' hosts equal the exploration's, apart from `developer.apple.com`, named in prose as the browser-only Game Porting Toolkit page. No file:line refs. Fixed: the daily Mach9 check also fetches `appcast.xml` from `github.com`. |
| RO9 Linux app README | Met | Line 43 names DXVK 3.1.1 and vkd3d-proton 3.1. |
| RO10 Versions test | Met | 9 tests pass. Docs `3.1.1` → `9.9.9` fails, and passes again once restored. In apply, vkd3d-proton bumped in a copy of `assets.json` also failed. |
| RO11 Project rules | Met | English only. 18 relative links, 0 broken. Version 1.14.0 unchanged. No new commit. `pubspec.lock` restored after each `dart test`. |

## Command output

```
## RO1
first paragraph: no jargon
0
12:ships Kron4ek's Wine 11.21 staging, with DXVK for Direct3D 8 to 11 and vkd3d-proton for Direct3D 12.
15:there are no fps or battery measurements yet.
"name": "wine"	"version": "11.21"
"name": "dxvk"	"version": "3.1.1"
## RO2
17:## Start here
Open Anyway     1
About This Mac  1
Rosetta         1
Catalog         0
Popular         1
bottle          3
New bottle      1
Add app         1
16:   **New bottle**, give it a name, and create it. The first one takes a few minutes.
```

RO3: the code the table was checked against (`platform_mac.dart`, `runtimes.dart`):

```
    return switch (exe?.directx) {
      'DX12' =>
        exe!.bits == 64 && _installed(home, 'd3dmetal') ? 'd3dmetal' : 'wine',
      'DX11' || 'DX10' =>
        ['dxmt', 'dxvk'].where((b) => _installed(home, b)).firstOrNull ??
            'wine',
      _ => 'wine',
    };
        'd3dmetal' =>
          exe.bits == 64 && (exe.directx == 'DX11' || exe.directx == 'DX12'),
        'dxmt' || 'dxvk' => exe.directx == 'DX10' || exe.directx == 'DX11',
        'dxvk9' => exe.directx != 'DX12',
  RuntimeKind.mach9 => const ['wine', 'dxmt', 'mtld3d'],
/// S2 on Mach9, without a scan (MG3): the launch option, the program's
/// exception, the bottle, then `auto`, which leaves the choice to Mach9.
```

RO4: `mach9.dart`:

```
    await _fetchText('$githubApi/repos/athei/mach9/releases/latest'),
  if (!_versionAtLeast(version, mach9Identity.minimumVersion)) {
/// temporary bottle runs the probe on the new version: a failure points the
/// link back to the previous one and throws [Mach9CheckFailed].
    // Offline, the last answer; with none, the user's own Mach9.app.
      latest = cachedMach9Latest(home);
    if (findMach9App() case final app?
        when latest == null || _versionAtLeast(app.version, latest.version)) {
  final team = await hostPlatform.signingTeam(app, deep: true);
  if (team != mach9Identity.team) {
```

RO5:

```
  final UpdateBloc _updates = kReleaseMode
      ? (getIt<UpdateBloc>()..add(const UpdateEvent.check()))
                  child: Text(l10n.updateNotNow),
                    onPressed: () => bloc.add(const UpdateEvent.install()),
490:  "updateNotNow": "Not now",
494:  "updateInstall": "Update",
4033:  "settingsUpdatesCheck": "Check now",
      'macos' => ('Bodega-$version-macos-arm64.dmg', 'SHA256SUMS-macos'),
          ? 'sudo pacman -U Bodega-$version-arch-x86_64.pkg.tar.zst'
```

RO6:

```
        keys: '<data>/system/prod.keys',
507:      return await Directory(folder).list(followLinks: false).toList();
514:      entry is File && entry.path.split('/').last.toLowerCase() == 'prod.keys';
33:  static const pollEvery = Duration(seconds: 3);
74:    _poll.cancel();
176:      if (_polling || status == null) return;
49:      status == null || status.keys
265:                    SwitchEvent.installKeys([keysFolder]),
how-to grep: empty
emulator/nxnative link grep: empty
```

RO7: every network call site in the app's `data/` and in the engine:

```
update_repository_impl.dart:74     releases list (start / Check now)
update_repository_impl.dart:143    sums file (on Update)
update_repository_impl.dart:155    the update (on Update)
dependency_repository_impl.dart:143  a runtime (on request)
anti_cheat_repository_impl.dart:29   anti-cheat list (once, then cached)
backend_repository_impl.dart:86,182  Mach9 / Wine Mono, pinned backend (on request)
install_repository_impl.dart:33      a launcher's installer (on request)
catalog.dart:151, engine.dart:923, backends.dart:49, dependencies.dart:1410  CLI downloads (on request)
mach9.dart:92,106   Mach9's latest release + appcast.xml (daily check, and install)
mach9.dart:182      Wine Mono's release (install)
mach9.dart:283,383,803  Mach9 DMG, Wine Mono MSI (install)
```

RO8:

```
docs: ['api.github.com', 'download.microsoft.com', 'download.visualstudio.microsoft.com', 'github.com', 'raw.githubusercontent.com', 'us.download.nvidia.com']
exploration: [the same, plus 'developer.apple.com']
only in docs: none
only in exploration: ['developer.apple.com']
0   (rows with file:line refs in docs)
```

RO10 and the engine suite:

```
00:00 +39: All tests passed!          (docs_versions_test + switch_links_test)
+7 -1: DXVK 9.9.9 is what packaging/linux/assets.json pins [E]
+8 -1: Some tests failed.            (mutation, then restored)
00:00 +9: All tests passed!           (restored)
01:52 +603 ~5: All tests passed!      (whole engine suite)
No issues found!                      (dart analyze)
```

RO11:

```
18 relative links, 0 broken
OK: version 1.14.0 (tag v1.13.0).
b511781 feat: the Switch page sets itself up
```

## Not run

- The app's `flutter test`: no app code changed.

## Found, out of scope

The app asks GitHub for Mach9's latest release at most once a day **on Linux too**, where Mach9 cannot run: there is no host guard in `checkMach9`. The docs state it as it is. A guard would be a small app fix, in a later change.
