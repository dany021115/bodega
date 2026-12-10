# Spec · Engine and CLI

Requirements DE1..DE12: the engine's runtimes, program reading, proposals, installs, Bodega's own fixes and the `ini` step, and their CLI verbs (`design.md` §1–§7). `engine/` is `packages/engine/`, where `dart test` and `dart run bin/bodega.dart` run. **The test home** is a temporary `BODEGA_HOME` with a fake runtime and the fake Wine of `engine_test.dart`; **the bottle** is a ready bottle `b` in it. **The fake installer** is a local file whose SHA-256 the test pins in place of the real one, and which the fake Wine "runs" by writing a file without Wine's mark at the marker the test names, and exiting with the code the test sets.

## DE1 · One part, one data file, generated data untouched
The engine shall hold the change in `engine/lib/dependencies.dart` (a `part`), `engine/lib/bodega_fixes_data.dart` (a library, hand-written), and edits to `fixes.dart`, `failures.dart`, `english.dart`'s tests and `bin/bodega.dart`. `fixes_data.dart` and `tool/import_fixes.py` shall not change.
- **Given** the branch, **when** `git diff --stat <base> -- packages/engine tool` runs, **then** it lists no `fixes_data.dart` and no `import_fixes.py`.
- **Check:** that command.

## DE2 · The runtime table
`const dependencies` shall hold the six rows of `design.md` §2, in that order, with their URLs, SHA-256, sizes, file names (`<id>-<arch>.exe`), arguments, DLLs, markers, imports and `windows`, and a comment naming where the pins come from (winetricks `20260125-next`, LGPL-2.1-or-later, by function name; highball-db `recipes/tweaks/vcrun2022.json` at `7a008d5`, CC0), with no code copied.
- **Given** `dependencies`, **then** the test reads the six ids in order, every URL starts with `https://download.microsoft.com/` or `https://download.visualstudio.microsoft.com/`, every SHA-256 is 64 lowercase hex characters, and `vcrun2008`'s x86 file is `(…/5D8C65CB-…/vcredist_x86.exe, 8742bcbf…d92, 4483040, vcrun2008-x86.exe, [/q])`.
- **Given** `BODEGA_NETWORK_TESTS=1`, **when** the network test runs, **then** each of the twelve files downloads with its pinned size and SHA-256; without the variable it is skipped.
- **Check:** `dart test test/dependencies_test.dart`; once, `BODEGA_NETWORK_TESTS=1 dart test test/dependencies_test.dart`, output pasted in `verify.md`.

## DE3 · Installed is read from the bottle
`dependencyInstalled(home, bottle, id, arch)` shall be true only when the row's marker resolves (the `*` folder matched without case among real folders, no link followed) to a regular file that starts with `MZ` and whose first 128 bytes hold neither `Wine builtin DLL` nor `Wine placeholder DLL`. `bottleDependencies(home, bottle)` gives the twelve `(id, arch, installed)`.
- **Given** the bottle with Wine's own `msvcr90.dll` (the mark in its first bytes) in `windows/winsxs/x86_microsoft.vc90.crt_1fc8b3b9a1e18e3b_9.0.30729.6161_none_deadbeef/`, **then** `vcrun2008 x86` is not installed; with a file there without the mark it is; with the folder named `x86_Microsoft.VC90.CRT_1fc8b3b9a1e18e3b_9.0.30729.6161_x-ww_d08d0375` it still is.
- **Given** the folder replaced by a link to a real folder holding such a file, **then** it is not installed; **given** a file there that does not start with `MZ`, **then** it is not installed.
- **Check:** `dart test test/dependencies_test.dart`.

## DE4 · Reading a program
`scanProgram(path)` shall return `(bits, imports, assemblies, besideIt)` as `design.md` §3 says, in another isolate, reading only headers and import tables, and null for a file that is not a PE for x86 or x86-64.
- **Given** a PE32 fixture importing `KERNEL32.dll` and `MSVCR90.dll`, delay-loading `mfc90u.dll`, with a manifest naming `Microsoft.VC90.CRT`, beside `binkw32.dll`, **then** the scan is `(32, {kernel32.dll, msvcr90.dll, mfc90u.dll}, {microsoft.vc90.crt}, {binkw32.dll})`.
- **Given** a PE32+ fixture importing `VCRUNTIME140.dll`, **then** `bits` is 64 and `imports` holds `vcruntime140.dll`.
- **Given** a fixture whose import table points past the end of the file, **then** the scan returns what it read before that point and throws nothing; **given** a text file or an ARM64 PE, **then** null.
- **Given** a 300 MB file made of a fixture's headers and zeros, **then** the scan reads fewer than 1 MB of it (counted by the test through a wrapper, or timed under one second).
- **Check:** `dart test test/dependencies_test.dart`.

## DE5 · Proposals
`appNeeds(home, bottle, key)` shall work out each app's needs by `design.md` §4's table, every time, storing nothing.
- **Given** Blur's fixture (`blur.exe`, PE32, importing `msvcr90.dll`) registered in the bottle and Bodega's `blur` fix, **then** its needs are one dependency `(vcrun2008, x86, recommended, knownFix, fix: blur, installed: false)` and no setting.
- **Given** a PE32 `tool.exe` importing `mfc100.dll` and `msvcr100.dll`, **then** one need `(vcrun2010, x86, recommended, notInWine, dll: mfc100.dll)`; **given** it imports only `msvcr100.dll`, **then** `(vcrun2010, x86, optional, imported, dll: msvcr100.dll)`; **given** `msvcr100.dll` also beside it, **then** no need.
- **Given** a PE32+ importing `vcruntime140.dll`, **then** `(vcrun2022, x64, optional, imported)`.
- **Given** a need whose runtime is installed (DE3), **then** it stays, with `installed: true`.
- **Given** a Steam game key, **then** no file is read for it and its needs come from fixes only.
- **Given** `nfs13.exe` registered and the `need-for-speed-most-wanted-2012` fix on the Mac host, **then** its needs hold one setting `(need-for-speed-most-wanted-2012, Sound, Reverb, 0, <state>)` (DE9); on the Linux host none.
- **Check:** `dart test test/dependencies_test.dart`.

## DE6 · Installing a runtime
`installDependency(home, bottle, id, arch, {file})` shall follow `design.md` §5's ten steps.
- **Given** the fake installer for `vcrun2008 x86`, **when** it installs, **then** the fake Wine got the installer with `/q`, then `reg add HKCU\Software\Wine\DllOverrides /v <dll> /t REG_SZ /d native,builtin /f` for `atl90`, `msvcm90`, `msvcp90`, `msvcr90` and `vcomp90`, in that order, and `dependencyInstalled` is true; the returned log is the installer's, labelled `vcrun2008-x86`.
- **Given** `vcrun2022 x86`, **then** a `reg add HKCU\Software\Wine\AppDefaults\<the installer's file name> /v Version /d win10` ran before the installer.
- **Given** an installer whose SHA-256 differs from the pin, **then** `ChecksumMismatch`, and nothing ran in the bottle.
- **Given** the installer exits 1, **then** `WineToolFailed(WineTool.installer, 1, log)`, and no `reg add DllOverrides` ran; **given** it exits 3010, **then** it counts as done.
- **Given** it exits 0 but writes no marker, **then** `DependencyNotInstalled(vcrun2008, x86, log)`.
- **Given** the bottle's wineserver running, **then** `BottleOpen(b)` before anything else; **given** `vcrun2099` or `arm64`, **then** `BadChoice(ChoiceKind.dependency, …)`.
- **Given** no `file`, **then** the installer comes from `_download` into `downloads/vcrun2008-x86.exe` (a `file://` URL in the test, as `_download` admits for tests), and a second install reuses it without fetching.
- **Given** Wine's own `x86_microsoft.vc90.crt_…_deadbeef.manifest` and `x86_microsoft.vc90.atl_…_deadbeef.manifest` in `winsxs/manifests`, **when** vcrun2008 x86 installs, **then** the installer runs with neither there, and after a good install `bottles/b/wine-manifests/` holds nothing; **when** the installer exits 1, **then** both are back in `winsxs/manifests` as they were.
- **Given** the fake wineserver busy for 2 seconds after the last `reg` (its `hang` file, removed by a timer), **then** `installDependency` returns only once it is idle, and a second install right after does not throw `BottleOpen`.
- **Check:** `dart test test/dependencies_test.dart`.

## DE7 · Bodega's own fixes
`bodega_fixes_data.dart` shall hold the two entries of `design.md` §6, and `gameFixes()` shall return the generated ones, then Bodega's.
- **Given** `gameFixes()`, **then** it holds the 18 generated fixes, then `blur` and `need-for-speed-most-wanted-2012`; a Bodega entry repeating a generated id makes it throw `CorruptData`.
- **Given** `fixForApp('/users/x/games/blur/blur.exe')`, **then** the `blur` fix; `fixForApp('steam:19680')` gives `alice-madness-returns` as today; a key whose file name no fix lists gives null.
- **Given** `GameFix.active` of the NFS fix, **then** it is empty, so a launch of `nfs13.exe` applies nothing and its log is as before.
- **Check:** `dart test test/fixes_test.dart` (new cases) and the existing fix tests unchanged.

## DE8 · The `ini` edit
`setIniValue(text, section, name, value)` shall change one key as `design.md` §6 says.
- **Given** `"[Display]\r\nWidth=2048\r\n[Sound]\r\nMusicVolume=8\r\nReverb=1\r\n[Gameplay]\r\n"`, **then** the result differs from it only in `Reverb=0`.
- **Given** `[sound]` and `reverb=1` in lower case, **then** the value changes; **given** LF line ends, **then** LF stays; **given** no `Reverb` in `[Sound]`, **then** `Reverb=0` follows the section's last line; **given** no `[Sound]`, **then** `[Sound]` and `Reverb=0` end the text, with its line end.
- **Given** a byte `0xE9` elsewhere in the file, **then** it is the same byte after the write.
- **Check:** `dart test test/fixes_test.dart`.

## DE9 · Applying a fix's settings
`fixSettingState(home, bottle, fix)` and `applyFixSettings(home, bottle, fixId)` shall resolve `%USERPROFILE%`, guard links and write as `design.md` §6 says, for the host's own `ini` steps.
- **Given** the bottle's profile `Documents` a link to `<tmp>/home/Documents` (the host's `HOME` in the test env) holding the NFS file with `Reverb=1`, **then** the state is `notApplied`; after `applyFixSettings`, the file holds `Reverb=0`, the state is `applied`, and no temporary file is left.
- **Given** no such file, **then** the state is `noFile` and `applyFixSettings` throws `MissingFile` with its path.
- **Given** the link pointing outside both the bottle and `HOME`, **then** `UnexpectedLink` and the file is unchanged.
- **Given** the bottle's wineserver running, **then** `BottleOpen`.
- **Given** a fix with no `ini` step for this host, **then** `applyFixSettings` does nothing.
- **Check:** `dart test test/fixes_test.dart`.

## DE10 · Failures
`DependencyNotInstalled(id, arch, log)` ("the installer of <id> (<arch>) finished, but Microsoft's files are not in the bottle: see <log>") and `UnexpectedLink(path)` ("a link in <path> leads outside the bottle and the home folder") shall be final `EngineFailure` subclasses with those English messages, and `ChoiceKind.dependency` shall read `dependency`.
- **Check:** `dart test test/english_test.dart` (one case each, message and `toString()`).

## DE11 · CLI
`bodega deps list|check|install` and `bodega fix apply` shall do what `design.md` §7 says, with usage lines, behind the host and runtime gate like `open`. The `deps` verbs are `depsVerb(args, out)` in the engine, which returns the work or null for a bad usage and writes its lines to `out`, as `switchVerb` does.
- **Given** `depsVerb`, **then** `['list', 'b']`, `['check', 'b', 'k']`, `['install', 'b', 'vcrun2008', 'x86']` and `['install', 'b', 'vcrun2008', 'x64', '/f.exe']` parse; `['install', 'b', 'vcrun2008']`, `['install', 'b', 'vcrun2008', 'arm64']` and `['nope']` give null, for which the CLI prints the usage and exits 64.
- **Given** the test home, **then** the `deps list` lines are twelve, each `<id> <arch> installed` or `<id> <arch> not installed <size> MB`; given Blur's fixture registered, the `deps check` line is `recommended vcrun2008 x86 (fix blur)`.
- **Given** a real scratch bottle (DN4), **when** `build/bodega deps list`, `deps check`, `deps install` and `fix apply` run, **then** they do what DE3, DE5, DE6 and DE9 say, output pasted in `verify.md`.
- **Check:** `dart test test/dependencies_test.dart`; DN4's run.

## DE12 · Everything green
- **Check:** `dart analyze && dart test` in `engine/`, output pasted in `verify.md`.

## DE13 · The WebView2 row (design §12)
`dependencies` shall end with `webview2`, as `design.md` §12.1–§12.6 says.
- **Given** `dependencies`, **then**:
  - the ids are the fourteen of RE1, then `webview2`;
  - `webview2`'s name is `Microsoft Edge WebView2`, its `imports`, `dlls` are empty, `windows` is null, and its `files` keys are exactly `{x64}`, the only row whose keys are neither `{x86, x64}` nor `{all}`;
  - its one file is kind `cab`, with the download `(https://msedge.sf.dl.delivery.mp.microsoft.com/…/Microsoft.WebView2.FixedVersionRuntime.158.0.4370.61.x64.cab, 46f5d06f…4567, 438710732, webview2-158.0.4370.61-x64.cab)`, `folder` `(Microsoft.WebView2.FixedVersionRuntime.158.0.4370.61.x64, 258 files, 991506725 bytes)`, counted from the cabinet's own file table, empty `take`, `into` `Program Files/Microsoft/WebView2 Fixed Version/158.0.4370.61`, marker `<into>/msedgewebview2.exe` (inside `into`), `minutes` 20, `registry` `[(HKCU\Software\Wine\AppDefaults\msedgewebview2.exe, Version, win7)]` and `env` `{WEBVIEW2_BROWSER_EXECUTABLE_FOLDER: C:\Program Files\Microsoft\WebView2 Fixed Version\158.0.4370.61}`, that is `C:\` and `into` with backslashes;
  - `msedge.sf.dl.delivery.mp.microsoft.com` is an allowed host, for `webview2` only; no other row has `folder`, `registry` or `env`.
- **Given** `BODEGA_NETWORK_TESTS=1`, **then** the network test also downloads the cabinet with its size and SHA-256.
- **Given** the bottle, **then** `bottleDependencies` and `deps list` give 26 lines, `webview2 x64 not installed 438.7 MB` among them; `depsVerb` parses `['install', 'b', 'webview2', 'x64', '/w.cab']`.
- **Check:** `dart test test/dependencies_test.dart`; once, `BODEGA_NETWORK_TESTS=1 dart test test/dependencies_test.dart -n "server"`.

## DE14 · A cabinet's folder, whole, and registry values (design §12.2–§12.4)
A `cab` file with `folder` shall move that folder of the cabinet whole into `into`, only once it holds the pinned count and bytes and a vendor's marker, after its settings are written and keeping the old tree until the new one is in place; every file's `registry` values shall be written after a good install, or for a `folder`, before it takes `into`'s place.
- **Given** a test row like `webview2`, its `folder` counted from the fixture's tree, and a fake cabinet holding `Microsoft.WebView2.FixedVersionRuntime.1.x64/msedgewebview2.exe` (Microsoft-like), `…/EBWebView/x64/EmbeddedBrowserWebView.dll`, `…/Locales/en-US.pak` and a top-level `stray.txt`, **when** it installs, **then**:
  - `into` holds exactly `msedgewebview2.exe`, `EBWebView/x64/EmbeddedBrowserWebView.dll` and `Locales/en-US.pak`, with that letter case (read from the folder listings, since APFS ignores case);
  - no `stray.txt` in it, and `windows/temp/bodega-<id>` is gone;
  - the fake Wine's `reg.log` holds `reg add HKCU\Software\Wine\AppDefaults\msedgewebview2.exe /v Version /t REG_SZ /d win7 /f`;
  - the status is `true`.
- **Given** an older tree in `into` holding an extra file, **when** it installs again, **then** the extra file is gone and the new tree is in place.
- **Given** `into`'s parent a link to a folder outside the bottle, **then** `UnexpectedLink`, and the outside folder is left as it was; the same for `into` itself as a link.
- **Given** a cabinet without that folder, **then** `DependencyNotInstalled`, nothing in `into`, no `reg add` of the row's values, and no temporary folder.
- **Given** an old `msedgewebview2.exe` alone in `into`, and a cabinet whose tree is cut short as a full disk leaves it (one DLL with fewer bytes; or the `.pak` missing), **then** `DependencyNotInstalled` each time, `into` holds the old file with its bytes, no `reg add`, and no temporary folder.
- **Given** the same old file, and a cabinet whose tree matches its pin but whose marker carries Wine's placeholder mark, **then** `DependencyNotInstalled`, the old file as it was, and no `reg add`.
- **Given** a row value the fake `reg` fails on, **then** `WineToolFailed` and no `into`; given an old tree in `into`, the same, with the old tree as it was and no temporary folder.
- **Given** an old tree in `into` holding a link to a folder outside the bottle, **when** it installs again, **then** the link is gone, never followed: the outside folder holds what it held, and `into` holds the new tree.
- **Given** an `extrac32` that writes nothing and exits 0 (the fake's `no-extract`), **then** `DependencyNotInstalled`, not a file-system error, nothing in `into`, no `reg add`, and no temporary folder.
- **Check:** `dart test test/dependencies_test.dart`.

## DE15 · The launch's variables of an installed runtime (design §12.6)
A launch through `_launchIn` that is not one of Bodega's own runs shall get the `env` of every install whose status is `true`, under every other variable.
- **Given** the `webview2` row's marker in place as a Microsoft-like PE, **when** a program runs in the bottle, **then** its environment holds `WEBVIEW2_BROWSER_EXECUTABLE_FOLDER=C:\Program Files\Microsoft\WebView2 Fixed Version\158.0.4370.61`: on Bodega's engine, on a Mach9 bottle, and with the Linux host.
- **Given** no marker, or a marker that carries Wine's placeholder mark, or the runtime's folder a link to a real one, **then** the variable is absent.
- **Given** the variable set by the bottle (`setBottleOptions(env:)`), by the program (`addApp(env:)`), by the app edit (`editApp(env:)`) or by the launch (`openApp(env:)`), **then** that value wins.
- **Given** a `dependencyTable` without `webview2`, **then** a launch works as before.
- **Given** the marker in place, **when** Bodega's own `regsvr32` runs in the bottle, **then** its environment has no such variable.
- **Check:** `dart test test/webview2_test.dart`.

## DE16 · A runtime without the program's arch is not proposed (design §12.7)
- **Given** a test row with only `x64` that a fix `requires`, and a 32-bit program of that fix, **then** `appNeeds` proposes nothing for it and throws nothing; for a 64-bit program it proposes `x64`.
- **Check:** `dart test test/dependencies_test.dart`.

## DE17 · A move leaves a runtime's own folder behind (design §12, Risks; PE12, EM1)
`moveBottle` shall leave out the `into` of every `folder` file of the table (matched without case) when it copies `drive_c`, and copy what sits beside it; the folders on the way are made in the new bottle when missing, never copied whole. A moved bottle then reads such a runtime as not installed, as the move's list and toast say, and the app's Install button brings back its files and its registry values together.
- **Given** a Rosetta bottle with WebView2's marker (a vendor's PE) and a file under its folder, plus `Program Files/Microsoft/Other/keep.txt`, **when** it moves to the Native engine, **then** the move returns `[webview2 x64]`, the moved bottle's status for `webview2 x64` is `false`, its folder is not there, and `keep.txt` and the bottle's other files are.
- **Check:** `dart test test/mach9_test.dart`.
