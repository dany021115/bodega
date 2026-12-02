# Exploration · Editable settings

## The request (2026-12-02)

Bodega uses some settings that the app shows nowhere and lets nobody change. The user asked for a list, then asked for the app to let them be edited.

**The five:**
1. the bottle's own environment variables;
2. a program's fixed graphics backend, which today can be removed but not created or changed;
3. the Switch emulator's headless mode;
4. the opt-in game fixes;
5. a hidden app that Bodega found by itself, such as a Steam game, which cannot be shown again.

**The base:** `origin/main` at `f882558` (v1.11.0), branch `feat/editable-settings`.

## 1 · The bottle's environment variables

**Engine:**
- `BottleSettings.env` (`packages/engine/lib/backends.dart:439` and on) is read from and written to `settings.json` (`backends.dart:620`, `:701`).
- **Every launch uses it, on both engines:**
  - `engine.dart:444` merges bottle, program and launch variables;
  - `engine.dart:462` puts them in the launch environment, after the backend's and the fix's variables and before the program's;
  - `mach9.dart:934` covers the Native engine;
  - `runtimes.dart:216` covers the rules.
- **The setter exists:** `setBottleOptions(..., Map<String, String>? env)` (`backends.dart:762`).
- **Nothing calls it with `env`:** not the app, and not the CLI.

**App:**
- `BottleRepository.setOptions` (`apps/bodega/lib/domain/repository/bottle_repository.dart:45`, `data/repository/bottle_repository_impl.dart:98`) has no `env` parameter.
- `BottleDetail` (`domain/entities/bottle_detail.dart:27` and on) has no `env` field.
- **What the app already has for a program's variables:**
  - the edit dialog has a `NAME=value` text field (`app/bloc/edit_app/edit_app_bloc.dart:55`);
  - `parseEnv` and its reverse (`app/bloc/run_options/run_options_bloc.dart:79`, `:94`) turn that text into a map, with `AppError.badEnvLine` (`domain/entities/app_error.dart:71`) for a bad line.
- That parser and that error can be reused as they are.

**Where it would go:** the bottle's settings column (`app/presentation/bottles/widgets/bottle_column.dart`). Its groups are Display (`:506`), Windows (`:592`) and Performance (`:630`), then the exceptions (`:715`) and Manage (`:772`).

## 2 · A program's fixed backend (the "exception")

**Engine:**
- `setBackend(home, name, backend, {String? exe})` (`backends.dart:720`) already sets, changes or removes a program's backend.
  - `auto` removes it and keeps the program's variables and HUD.
  - It checks the backend against the bottle's runtime (`_checkChoiceFor`).
  - The program's key is its exe file name, lowercased (`_exeKey`, `backends.dart:394`).
- A Steam game's program is `steam.exe`, so all its games share one exception, as they already share the HUD (`apps.dart`, `setAppHud`).
- **The CLI** sets it: `bodega backend set <bottle> <backend> --exe <name.exe>`.
- **The catalog** sets one on install (`catalog.dart:164`–`181`).

**App:**
- **Removing one:**
  - the bottle column lists the exceptions as `exe → backend` and only has a remove button (`bottle_column.dart:715`–`737`);
  - that button runs `BottleDetailEvent.removeException`, which calls `setBackend(name, 'auto', exe:)` (`app/bloc/bottle_detail/bottle_detail_bloc.dart:85`).
- **No way to create or change one:**
  - the app's menu (`app/shared/widgets/app_menu.dart`) has open, edit, options, HUD, native options, open with Rosetta, library and hide;
  - "Run with options" (`RunOptionsBloc`) picks a backend for one launch only;
  - its "save as launcher" (`LibraryRepository.saveLauncher`) saves title, args and variables, but not the backend.
- **What the app knows about a program:**
  - `LibraryApp` (`domain/entities/library_app.dart`) has the program's variables and HUD, but not its backend;
  - `BottleDetail.exceptions` (`ProgramBackend(exe, backend)`) has them all.

## 3 · The Switch emulator's headless mode

**Engine:**
- `SwitchSettings = ({String? picked, bool fullscreen, bool headless})` (`packages/engine/lib/switch.dart:83`), with `headless: true` by default (`:304`).
- `setSwitchOptions(home, {fullscreen, headless})` (`:325`) sets it.
- **What headless passes:** `--no-gui --use-main-config` (`:137`). There is one emulator row with headless flags.
- **The CLI:** `bodega switch option fullscreen|headless on|off`.

**App:**
- `SwitchRepository.setFullscreen` (`domain/repository/switch_repository.dart:32`) has no headless.
- The status panel only has the fullscreen switch (`app/presentation/switch/widgets/switch_status_panel.dart:200`).
- The status the app reads has `fullscreen` (`data/repository/switch_repository_impl.dart:50`), not `headless`.

## 4 · Opt-in game fixes

**Engine:**
- `GameFix.optIn` (`packages/engine/lib/fixes.dart:180`): "shown but never applied by itself: it costs something".
- `active` (`fixes.dart:188`) is empty for an opt-in fix, so its steps never run anywhere.
- **Where `active` is used:**
  - `engine.dart:409` (the launch);
  - `fixes.dart:364` (`gamePlan`);
  - `fixes.dart:408` (`setGameConfig` off, which deletes the registry values);
  - `fixes.dart:504` (the registry at launch);
  - `fixes.dart:197` (`needsLaunchEnv`, `apps.dart:487`).
- **The CLI** marks them (`bin/bodega.dart:91`, `:268`, `:343`, `:354`). `bodega fix apply` only applies settings-file steps (`applyFixSettings`), so opt-in steps cannot be turned on there either.
- **How a per-app choice is stored today:** `configOff` (`backends.dart:474`), a set of app keys in `settings.json`, is the per-app switch "use this game's configuration".

**The data:** 2 of the 893 entries are opt-in. Both come from highball-db (CC0); Bodega has none of its own.

| Entry | Steps | What it does |
|---|---|---|
| **`half-life-2`** | four registry values under `HKCU\Software\Valve\Source\hl2\Settings` (`DXLevel_V1=95` and a graphics card) | moves the game from its DirectX 8 path to DirectX 9: HDR and better water, at about a fifth of the frame rate (65 → 52 fps on an M4) |
| **`raceroom-racing-experience`** | one registry `DllOverrides` (`RRRE64.exe`: `d3d9=n,b`) | highball's fix also copies a DXVK 3.1 `d3d9.dll` beside `RRRE64.exe`. **That copy step was not imported**, because Bodega's importer keeps only what the engine can apply. |

With only the override, the game would load whatever native `d3d9.dll` it finds first. That is not the fix, and it could change which layer runs.

**App:**
- `GameConfig` (`domain/entities/game.dart:55` and on) has `steps` and `requires`, but no `optIn`.
- The installed game row (`app/presentation/bottles/widgets/games_section.dart`, `_GameRow`) has the switch "Use this game's configuration" (`AppGamesEvent.setOn`).

## 5 · A hidden app that Bodega found

**Engine:**
- `hideApp` (`packages/engine/lib/apps.dart:219`):
  - forgets a registered app;
  - puts every hidden key in `hidden`, in `apps.json`.
- `_appsIn` (`apps.dart:314`) leaves out every key in `hidden` (`:321`) from the apps it finds: shortcuts and Steam games.
- **Only `_registerApp` takes a key out of `hidden`** (`apps.dart:146`):
  - a program the user adds again comes back;
  - a Steam game or a shortcut has no way back.

**App:** hiding is on the bottle page (`app/presentation/bottles/bottle_detail_page.dart:132`) and in the library (`app/presentation/library/library_page.dart:98`). There is no "show hidden".

## Project rules that apply

- **Language** (`.claude/CLAUDE.md`): everything in git is in English, and `.sdd/` too.
- **Text:**
  - new UI text goes in `app_en.arb` with its description, and in `app_es.arb` (`test/l10n_parity_test.dart`);
  - errors are codes worded in `app/shared/text/error_text.dart`.
- **Layers:**
  - only `data/` imports the engine (`tool/check_layers.sh`);
  - blocs with `bloc_test`, and new screens in `test/app/pages_test.dart`, at its widths, in both languages.
- **Releases:** `bump-version` before the commit. This is a feature, so minor: 1.11.0 → 1.12.0. That is the same number PR #31 proposes, so whichever lands second takes the next one.
- **Wine and the emulator:** agents run Wine only headless and never start the Switch emulator. The real checks of these settings are the user's.

## Open questions for the proposal

1. **Where the bottle's variables go.**
   - **Recommendation:** one row, "Variables", in the bottle's settings, opening a dialog with the same `NAME=value` text field as the edit dialog.
2. **Where a program's backend goes.**
   - **(a) In the edit dialog**, beside title, arguments, variables and icon. This is the recommendation: the dialog already holds the program's own settings.
   - **(b)** A new menu entry.
   - **Either way:**
     - the values are "Automatic" plus the backends of the bottle's runtime;
     - a Steam game says that every Steam game of the bottle shares it;
     - the bottle's exception list keeps its remove button.
3. **The headless switch:** beside fullscreen on the Switch page, on by default as today.
4. **Opt-in fixes.**
   - **(a)** A per-app switch on the installed game row, stored like `configOff`, shown only for opt-in entries, with the entry's note.
   - **The RaceRoom question:** should it be offered, since Bodega's data lacks the DLL it needs?
   - **Recommendation:**
     - offer opt-in switches only for entries whose steps all made it through the importer;
     - make the importer write a flag for that, and drop RaceRoom's opt-in until the copy step can be applied.
5. **Hidden apps.**
   - **Recommendation:** "Hidden apps (N)" on the bottle page, listing the found apps that are hidden, each with "Show".
   - A registered program that was hidden is forgotten, and comes back by adding it again, as today.
