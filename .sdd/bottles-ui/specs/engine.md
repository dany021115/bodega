# Engine

Everything in `packages/engine`, with tests that use the existing fake Wine. A bottle path never follows links: `dosdevices/z:` points to `/`.

## Milestone 1

### M1 · `apps.json` without losing data
`bottles/<b>/apps.json` stores `{"apps": [{id, title, exe, args, installedAt}], "hidden": [key]}`.

- Without `apps.json`, an existing `app.json` counts as the only application.
- The first write creates `apps.json` and only then deletes `app.json`.
- Atomic write, like all of the engine's JSON. A broken file gives an error; it is not ignored.

**Scenarios (test `apps.json`):** an old bottle lists its application; after adding another one, both remain and `app.json` disappears; broken, an error with the path.

### M2 · Application key
Each application has a `key`: the exe path relative to `drive_c`, in lowercase and with `/`, or the absolute path if it is outside, or `steam:<appid>`.

**Scenario (test `appKey`):** `C:\Program Files\X\A.EXE` and `Program Files/X/a.exe` give the same key.

### M3 · Reading `.lnk`
`readLnk(path)` returns `{target, args, workingDir}` or `null`, never an error. It supports a local path in `LinkInfo` and ANSI or Unicode strings.

**Scenarios (test `readLnk`):** bytes with the real shape of `Steam.lnk`; with arguments; truncated or without a header, `null`.

### M4 · Detection
`bottleApps(home, bottle)` returns the registered ones first and then the ones detected in `users/*/Desktop`, `users/*/AppData/Roaming/Microsoft/Windows/Start Menu/Programs` and `ProgramData/Microsoft/Windows/Start Menu/Programs`, in alphabetical order.

- Title: the name of the `.lnk` without its extension.
- Only `.exe` targets that exist inside `drive_c`.
- Left out: those in `hidden`, and `unins*.exe` and `uninstall*.exe`.
- No duplicates by key. The registered one wins.

**Scenarios (test `bottleApps`):** three `.lnk` files pointing to the same exe give one; one pointing to the registered exe does not duplicate it; an uninstaller and one pointing to a URL don't show up; a `z:` in the tree is not walked.

### M5 · Steam games
If `Program Files (x86)/Steam/steam.exe` exists, each `steamapps/appmanifest_*.acf` with bit 4 set in `StateFlags` gives an application:

- `key` equal to `steam:<appid>`, `title` equal to `name`, `exe` Steam's own, and `args` `-applaunch <appid>`.
- Left out: `228980`, Steamworks Common Redistributables.

**Scenarios (test `steam games`):** Muck shows up and the redistributables don't; a half-finished install doesn't show up; without Steam, none.

### M17 · Steam's other libraries
Games in the libraries `steamapps/libraryfolders.vdf` lists show up as M5's, each id once.

- A library's drive letter is found as Wine finds it: `C:` is `drive_c`, any other is the target of `dosdevices/<letter>:`.
- That link is read to find a folder Steam itself named. Only that folder's `steamapps/` is listed, one level, for `appmanifest_*.acf`; no link under it is followed.
- A library that is not there (a disk not connected) or whose letter the bottle lacks adds nothing.
- A fix's `file` step still writes only in the prefix's library (GF2): for a game elsewhere it finds no file.

**Scenarios (test `steam games`):** games on another drive, through an absolute and a relative drive link, and in another folder of `C:`; a game in two libraries once; a missing drive and a missing folder add nothing; a linked manifest is not read.

### M6 · Open and register
- `openApp(home, bottle, {key, backend, hud})`: without `key`, it opens the first registered one, or the first one if there are no registered ones.
- `addApp` allows several, and rejects the same exe by key.
- `hideApp(home, bottle, key)`: a registered one is removed; a detected one goes to `hidden`.
- `listBottles` gives `apps` instead of `app`. `installedApps` gives those of all bottles, and is still the basis of `bodega apps`.
- `bodega open <bottle> [key]`.

**Scenarios (tests `addApp`, `openApp`, `hideApp`):** two applications open their own program; `open steam` without a key opens Steam; the same exe twice, an error; once hidden, it is not listed again; the CLI on `steam` gives the same as before.

### M7 · Icons
`appIcon(home, app)` returns the path of an image or `null`, never an error.

- **With an exe:** extracts the largest icon from `.rsrc` to `bottles/<b>/icons/<key hash>.ico`. If the `.ico` is newer than the exe, it doesn't read the exe again.
- **Steam games:** `appcache/librarycache/<appid>/` with its 40-character `<hash>.jpg`, or `logo.png`.

**Scenarios (test `appIcon`):** PNG and DIB from a PE built in the test; without `.rsrc`, `null`; not a PE, `null`; the second time it uses the cache.

## Milestone 2

### M8 · Bottle settings
`settings.json` gains `highRes` (false), `dlss` (false), `avx` (true), `windows` (`win10`) and `env` (empty). Without them, the default values apply.

- `avx` false **removes** `ROSETTA_ADVERTISE_AVX` from the environment.
- `dlss` adds `D3DM_ENABLE_METALFX=1` and `DXMT_ENABLE_NVEXT=1`.
- Environment order: backend, bottle, program, and whatever that launch adds.

**Scenarios (test `settings`):** a bottle without these fields gets the defaults; the environment changes as described, checked in the fake Wine's log.

### M9 · High resolution
`setHighRes(home, bottle, value)` stops the bottle if the value changes, and with `reg add` writes `HKCU\Software\Wine\Mac Driver\RetinaMode` (`y` or `n`) and `HKCU\Control Panel\Desktop\LogPixels` (192 or 96). It returns whether it stopped the bottle, like `setSync`.

**Scenario (test `setHighRes`):** with the fake Wine, the two commands and the saved setting; repeating the value stops nothing.

### M10 · Windows version
`setWindowsVersion(home, bottle, version)` runs `winecfg -v <version>` and saves it. It accepts `win11`, `win10`, `win81` and `win7`; anything else, an error.

**Scenario (test `setWindowsVersion`):** the command with the fake Wine; `foo`, an error without changing anything. **Real, headless:** `winecfg -v` answers with what was set.

### M11 · Launch with options
`runInBottle` and `openApp` gain `env` and `avx`. `addApp` gains `args` and `env`, the latter stored in the exe's `programs` entry.

**Scenario (test `runInBottle`):** `env` reaches the program; `avx: false` removes the variable only for that launch.

### M12 · Install into an existing bottle
`installEntry(…, bottle: b, intoExisting: true)` does not create a bottle or change its backend or its sync: it adds the program's exception, the registry entries and the application. Without `intoExisting`, it still rejects a bottle that exists. If the entry asks for a different sync, it returns the warning through `onStep`.

**Scenarios (test `installEntry`):** two entries in one bottle, both remain; the bottle's sync doesn't change; a bottle that isn't set up, an error.

## Milestone 3

### M13 · Duplicate and rename
- `duplicateBottle(home, source, destination, {stop})`: copies the source with `HostPlatform.cloneTree` (`cp -cpR` on the Mac, `cp -a --reflink=auto` on Linux: a clone where the disk can, a plain copy where not) into a folder of its own, `bottles/.tmp-duplicate-<random>`, so that two copies never share one; empties the copy's `logs/` and renames it.
  - An open bottle is refused with `BottleOpen`, as rename refuses it; with `stop` it is closed first.
  - A destination that exists or has an invalid name, a missing source, or a source folder that is itself a link, is an error that touches nothing: the source is not stopped.
  - Nothing locks the source during the copy. If a wineserver runs in it when the copy is made, or Wine saved a registry file meanwhile, the copy is thrown away with `BottleOpen`. The destination is checked again just before the rename.
  - A copy that fails leaves nothing behind, and a failed cleanup never hides the error that came first. A `bottles/.tmp-duplicate-*` folder a day old, left by a crash, is removed by the next copy.
  - A failing preparation of the new bottle (gamepads, layers) is not an error: every launch prepares its bottle again.
  - `listBottles` ignores the folders that start with a dot, so the copy is not listed while it is made.
  - CLI: `bodega duplicate <bottle> <name> [--stop]`.
- `renameBottle(home, source, destination)`: stops the bottle and renames it.

**Scenarios (test `duplicateBottle`, `renameBottle`):** links are still links and `z:` points where it pointed before; the copy is independent and has none of the source's logs; an open bottle is refused, and with `stop` it is closed; a taken, invalid or missing name, or a linked bottle folder, touches nothing; two copies at once both work; a bottle started, or a registry saved, during the copy throws it away; a name taken during the copy is a clear error; a copy that fails, or one left by a crash, leaves nothing. **Real, headless:** a program runs in the copy and in the renamed bottle.

### M14 · Export and import
- `exportBottle(home, bottle, file, {stop})`: creates a `.tar.gz` of the bottle with `tar`, without its `logs` and with its `icons`.
  - An open bottle is refused with `BottleOpen`, as duplicate refuses it; with `stop` it is closed first. A bottle that is itself a link, a missing bottle, or a folder for `file` that does not exist, is an error that touches nothing.
  - The archive is written beside `file` as a hidden `.part` and renamed over `file` at the end: a failure leaves nothing, and a `file` that was there is replaced only by a whole archive. As in M13, nothing locks the bottle: one that was started, or whose registry Wine saved, meanwhile throws the archive away with `BottleOpen`.
  - Links go in as links and are not followed: `z:` still points to `/`.
- `importBottle(home, file)`: reads the archive before extracting any of it, and refuses it with `BadBottleArchive` unless it holds a single folder, with no absolute path and no `..`, made only of files, folders and links (no hard links or devices), with nothing under a link of its own. Its folder must be a valid bottle name (`BadBottleName`) and hold `prefix/` (`IncompleteArchive`); a file that is not an archive is `BadBottleArchive` and one that is not there is `MissingFile`. It extracts to `bottles/.tmp-import-<random>` and renames it. If the name exists it appends `-2`, `-3`, … (the name stays within 64 letters). It returns the name. A failure leaves nothing behind, and a folder of a crash a day old is removed by the next import. The bottle's links come as they are, like its programs: an archive from someone else is as safe as that person.
- `listBottles` ignores anything that starts with a dot.
- CLI: `bodega export <bottle> <file.tar.gz> [--stop]`, `bodega import <file.tar.gz>`.

**Scenarios (test `exportBottle`, `importBottle`):** a round trip that keeps `z:`, the settings and the icons and none of the logs; a repeated name, `-2` and `-3`, also at 64 letters; an open bottle is refused, and with `stop` it is closed; a missing bottle or folder, and a link as the bottle, leave nothing and keep a file that was there; a bottle started during the export throws it away; an archive with two roots, a `..`, an absolute path, a hard link, something under a link, a link as its folder, an empty one, one that is not an archive, one without `prefix/` or with a folder that is not a bottle name, leaves nothing; a leading `./` is fine; a folder a crash left is cleared. **Real, headless:** a bottle exported and imported on this machine opens a program, as the original does.

### M15 · Installer cache
`downloadsSize(home)` and `clearDownloads(home)`, which deletes what is in `downloads/` without following links. If `downloads/` is itself a link, it is not Bodega's folder: the size is 0 and emptying it is an error that deletes nothing. CLI: `bodega downloads [clear]`.

**Scenarios (test `downloads`):** the size, and emptying it; a link inside goes and what it points to stays; a linked `downloads/` is left alone.

### M16 · Another data folder
`chooseHome(env, folder)` saves the folder Bodega uses from then on, in `data-folder` inside the host's default home, so the app and the CLI agree; `null`, or the default folder itself, removes the choice. Nothing is moved or copied. `BODEGA_HOME` wins over the choice.

- Only a folder that is empty (a `.DS_Store` aside) or already a data folder (it holds `bottles/` and `runtimes/`) is taken. Anything else is refused: on a disk that ignores case, a home folder's `Downloads` would be Bodega's `downloads/`.
- The disk must take symbolic links, which a Wine prefix needs.
- If the chosen folder has no `bottles/` at start (a disk not connected), `bodegaHome` fails and creates nothing.
- CLI: `bodega folder [<path>|default]`.

**Scenarios (test `data folder`):** choosing and going back; a folder with files, a missing one and a disk without links are refused and the choice stays; a missing chosen folder is an error and nothing is created; `BODEGA_HOME` wins.

### M18 · Old run logs
A launch keeps the newest 20 run logs of its bottle, and the newest 20 of Bodega's own settings runs besides (labelled `reg`, `pads`, `retina`, `user`, `windows` or `tasklist`), which are counted apart so that they never push a game's run out. An older run goes with its `.pid` and `.exit`. It stays while it may be alive: its process runs, the program its `.pid` names still runs in the bottle (ER4), or it has neither `.pid` nor `.exit` and was written in the last day. Only files named as Bodega names them are deleted: anything else in `logs/`, `logs/perf/` included, stays, and no link is followed. A file that cannot be deleted never stops the launch. Switch's `switch/logs/` is not covered.

**Scenario (test `run_logs`):** each of the cases above, with a fake Wine.
