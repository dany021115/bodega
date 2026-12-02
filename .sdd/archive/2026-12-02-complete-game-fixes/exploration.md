# Exploration · complete-game-fixes

## The problem

**The user's ask (2026-12-02):** "más juegos con arreglo completo". Bodega should learn the highball-db recipe steps it skips today, so that fewer per-game fixes are incomplete.

**Today:** `tool/import_fixes.py` keeps only:
- `environment` steps whose variable is in `ENV_ALLOWED`;
- `registry` steps under HKCU or HKLM\Software;
- `dlloverride` and `renderer`.

Any other step is counted in the importer's report and marks the entry `partial` (`tool/import_fixes.py:124`, `:156`). At the pinned commit `bc72f85`, **16 of 893 games are partial**.

**What `partial` changes today:** only the opt-in fixes. `GameFix.optInOffered` is `optIn && !partial` (`packages/engine/lib/fixes.dart:192`).
- A partial fix that is not opt-in still applies the steps it kept.
- The user is not told that some steps were left out.
- Of the 16, only RaceRoom is opt-in, and its fix is never offered.

## The 16 partial entries, by what is missing

Measured on 2026-12-02:
- the recipes, from the pinned tarball the importer downloads;
- Bodega's files, read with `strings`/`grep` from the installed runtime (`engine-wine-11.0-20261126T152916Z-release` and `primer-build`) and from `backends/` in `~/Library/Application Support/Bodega`.

| Game | Missing step(s) | What Bodega has | Verdict |
|---|---|---|---|
| nuclear-option | `file`: writes `steam_appid.txt` in the game folder | nothing writes files | **feasible**: a new step kind |
| portal-1 | `file`: `portal/cfg/autoexec.cfg` (2 lines) | nothing | **feasible**, but it may overwrite a user's own file |
| portal-2 | `file` ×2: `cfg/video.txt`, `cfg/autoexec.cfg` | nothing | **feasible**, same risk; `video.txt` is the game's own settings file, and the recipe's version holds only the HDR line |
| csgo-legacy | `copy`: Wine's `engine/lib/wine/i386-windows/d3d9.dll` → the game's `bin/d3d9.dll`, as native | the runtime has that file, at the same relative path | **feasible**, but the game names an anti-cheat (VAC, verdict `warning`) |
| raceroom-racing-experience | `copy`: `renderers/d9vk-modern/wine/x86_64-windows/d3d9.dll` → `Game/x64/d3d9.dll`, as native | the closest is the `dxvk9` backend (DXVK's d3d9). **It has no pin and no build**: only a copy placed by hand (`.sdd/archive/2026-11-23-mach9-parity/exploration.md:114`). The installed `dxvk` backend (DXVK-macOS 1.10.3) has no `d3d9.dll`. | **blocked** until `dxvk9` can be installed |
| forza-horizon-6 | `sync: msync` | `msync` is the Mac's default (`platform_mac.dart:179`); a bottle can be set to `none` (`engine.dart:476`) | **feasible**: a sync step for the launch. The original spec already called it "Bodega's default" (`.sdd/game-configurations/proposal.md:78`). Its `requires concrt140-native` is skipped but does not mark it partial. |
| counter-strike-2 | `dxvkconfig` for `exe: csgo.exe`: `dxvk.enableAsync`, `d3d9.maxAvailableMemory`, `d3d9.customDeviceId` | Bodega's DXVK reads only `DXVK_CONFIG_FILE`, not `DXVK_CONFIG` (strings of `backends/dxvk/.../d3d11.dll`) | **feasible but useless**: the step names `csgo.exe`, not CS2's exe, its options are d3d9's, and the fix's Mac backend is `dxmt` |
| detroit-become-human (+ demo) | `MVK_CONFIG_SHADER_COMPRESSION_ALGORITHM`, `MVK_CONFIG_SHOULD_MAXIMIZE_CONCURRENT_COMPILATION`, `HB_MVK_LENIENT_INTERFACES` | Bodega's `libMoltenVK.dylib` has both `MVK_CONFIG_*` strings, not `HB_MVK_LENIENT_INTERFACES` | the two MoltenVK variables are **feasible** (allow-list). The entry **stays partial**: `HB_MVK_*` is a Highball MoltenVK patch. |
| diablo-ii-resurrected | `HB_FIBER_MIRROR=0`, `CX_APPLEGPTK_LIBD3DSHARED_PATH=${frameworks}/renderer/d3dmetal/external/libd3dshared.dylib` | Bodega's d3dmetal backend **already sets** `CX_APPLEGPTK_LIBD3DSHARED_PATH` to its own copy (`platform_mac.dart:254`), and `ntdll.so` reads it. `HB_FIBER_MIRROR` is in no Bodega file: `0` turns off a Highball feature Bodega does not have. | **could be complete** if the importer knows both are covered. To decide. |
| tomb-raider-iv-vi-remastered | `CX_FWD_COMPAT_GL_CTX=1` | **Bodega's Wine reads it**: the string is in `winemac.so` of both runtimes (CrossOver's LGPL Wine tree) | **feasible**: allow-list |
| the-sims-legacy-collection | `MVK_SHADOW_IMPORT=1` | not in Bodega's `libMoltenVK.dylib` (another build's patch; verified on `x64-sikarugir10.0_6`) | stays partial |
| onimusha ×2, pragmata demo | `HB_TSSHIM_ATOMIC64=1` | in no Bodega file (Highball's D3DMetal shim) | stays partial |
| microsoft-flight-simulator-2024 | 6 `HB_FEX_*`/`FEX_*`/`HB_MVK_*` variables, renderer `vkd3d`, Highball's arm64 engine | none of it | stays partial |

**What it adds up to:**
- **Become complete:**
  - nuclear-option, portal-1 and portal-2 (`file`);
  - csgo-legacy (`copy`);
  - forza-horizon-6 (`sync`);
  - tomb-raider (`CX_FWD_COMPAT_GL_CTX`);
  - counter-strike-2 (`dxvkconfig`, with no effect);
  - diablo-ii, if its two variables count as covered.

  That is **up to 8**.
- **Gain steps but stay partial:** the two Detroits (`MVK_CONFIG_*`).
- **Stay partial:** raceroom (no `dxvk9`), sims, the onimusha ×2, pragmata and MSFS.

## The code it touches

**The importer:** `tool/import_fixes.py`
- `ENV_ALLOWED` at `:36`, with its comment saying `MVK_*` belongs "to the arm64 line" (`:34`). Wrong for the two `MVK_CONFIG_*` variables, which Bodega's x86_64 MoltenVK reads.
- `convert` at `:96`: the step kinds; `partial = True` at `:124`.
- `fixes_data.dart` is generated by this tool only: never edited by hand (project rule).

**The engine:** `packages/engine/lib/`
- **`fixes.dart`:**
  - `FixStep` (`:18`), with the allowed kinds at `:29`: `env`, `registry`, `dlloverride`, `ini`. `ini` is Bodega's own kind: the user applies it once, never at launch (D9).
  - `forRosettaOnly` (`:52`) already lists `MVK_` and `DXVK_`, so a Mach9 bottle leaves them out.
  - `partial` (`:189`) and `optInOffered` (`:192`); `stepsFor` (`:197`) leaves out `ini`.
  - `GamePlan` (`:331`), which the game page shows: env, overrides, registry, ini, requires.
  - `_applyFixRegistry` (`:565`): registry steps, run with `reg add` at every launch from the app.
  - `_settingsPath` (`:636`), `_settingsFile` (`:649`, the guard: a file must resolve inside the prefix or under HOME, else `UnexpectedLink`), `fixStepState` and `applyFixSettings` (`:689`, refuses while the bottle runs; writes through a temporary file renamed over it). This is the pattern a `file` step would follow.
- **`apps.dart`:** `:536`–`:539`, `openApp` applies the registry before the launch and warns when an open Steam would not pass the variables on. At `:451`/`:458`, Steam games are found only in the library inside the prefix, `Program Files (x86)/Steam/steamapps`, found without case. That is the same root the recipes' `file`/`copy` paths use.
- **`engine.dart`:**
  - `:421`–`:476`: the launch environment (backend, then the fix, then bottle, program and launch);
  - `:476`: sync from the bottle's setting;
  - `:430`: the fix's DLL overrides.
- **`platform_mac.dart`:**
  - `syncEnv` (`:182`): only `none` sets `WINEMSYNC=0`;
  - `dxvkEnv` (`:191`): no `DXVK_CONFIG_FILE` today;
  - `backendEnv` (`:219`): `dxvk9` uses `_layer(home, 'dxvk9')`, and `d3dmetal` sets `CX_APPLEGPTK_LIBD3DSHARED_PATH` (`:254`).

**The app:**
- `game_repository_impl.dart:137` and `game.dart:83` carry `optInOffered`.
- `games_section.dart:163` shows the opt-in switch only when it is offered.
- The game page lists the plan's steps; new kinds would need rows there and ARB text.

## Project rules that bound it

- **Data comes from highball-db (CC0)** at the pinned commit, through the importer. Nothing from CrossOver's proprietary parts: `CX_*` variables that Bodega's LGPL Wine reads are fine to set.
- **Never follow symlinks inside a bottle** (`dosdevices/z:` is `/`). Writes go through a guard like `_settingsFile`.
- **Anti-cheat:** don't help bypass it. The engine already holds back D3DMetal's hookable thunks for games that name one (CLAUDE.md). Copying a DLL into a VAC game's folder is the same kind of change.
- **Mach9's tree** is never edited. Copy sources name Highball's x86_64 layout, so they only make sense in Rosetta-engine bottles.
- **Agents run Wine headless only**: checks on real bottles use files and `reg`, never a game.
- **Check against the real thing:** the claims above come from the installed files, not from docs.

## Side findings, outside this change

- **`DXVK_CONFIG` is not read by Bodega's Mac DXVK** (1.10.3, only `DXVK_CONFIG_FILE`). MSFS 2024 keeps it, harmlessly: its fix is for Highball's arm64 engine.
- **47 games `require` Steam in the bottle**, which the importer skips without marking them partial. That is a separate feature.
- **Nothing tells the user that a fix is incomplete.**

## Open questions for propose

1. **`file` steps:** applied at every launch, like registry, or once at the user's word, like `ini` (D9)?
   - Portal's `autoexec.cfg` may be the user's own.
   - Portal 2's `video.txt` is the game's settings file: replacing it resets the other video settings.
   - My lean: like `ini`, the user applies it; Bodega writes only a missing file or one that differs, and shows which.
2. **`copy` steps into a game that names an anti-cheat (csgo-legacy, VAC):** skip them there, as the hookable thunks are skipped, or treat them as any other game?
3. **RaceRoom:** leave it partial and say why, or first give `dxvk9` a pin and a build, which is a separate piece of work?
4. **Variables that Bodega already covers** (`CX_APPLEGPTK_LIBD3DSHARED_PATH`, `HB_FIBER_MIRROR=0`): a small "covered" list in the importer, with the reason for each, so Diablo II is complete? Or keep them out and keep it partial?
5. **`dxvkconfig`:** implement it faithfully, as a per-bottle `dxvk.conf` passed with `DXVK_CONFIG_FILE` and `[exe]` sections, even though its only user (CS2) gets nothing from it? Or count it as covered and say so?
6. **Should the game page say a fix is incomplete**, and which steps were left out? Today it is silent.
