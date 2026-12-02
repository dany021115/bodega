# Design · Editable settings

`engine/` is `packages/engine/`, and `lib/` is `apps/bodega/lib/`.

## §1 · The bottle's variables

**Engine:** no change. `setBottleOptions(home, name, env: map)` replaces the whole map, and an empty map removes them.

**App:**
- `BottleDetail` gains `@Default({}) Map<String, String> env`, filled from `bottleSettings(home, name).env`, which the detail already reads.
- `BottleRepository.setOptions` gains `Map<String, String>? env`.
- `BottleDetailEvent.setEnv(String text)`:
  - `parseEnv(text)` either gives `AppError.badEnvLine` in the state, or calls `setOptions(env:)` and reloads.
- **The UI** is a row in the Performance group (`bottle_column.dart:630`):
  - title "Variables";
  - the note says how many there are, or "None";
  - a button opens `showBottleEnvDialog`, a multi-line text field in `envText` form, with Save and Cancel, and a line saying they reach every program of the bottle.
- **The parser stays where it is** (apply, 2026-12-02). `parseEnv` and `joinEnv` stay in `app/bloc/run_options/run_options_bloc.dart`. `EditAppBloc` already imports them from there, and `BottleDetailBloc` does the same.

## §2 · A program's backend

**Engine:**

```dart
/// [exe]'s exception in [bottle], or null when it follows the bottle (A2).
String? programBackend(String home, String bottle, String exe) =>
    _settings(_existing(home, bottle)).programs[_exeKey(exe)]?.backend;
```

**App:**
- **`LibraryApp`** gains:
  - `String? backend`;
  - `@Default([]) List<String> backendChoices`: the backends installed for the bottle's runtime, read once per bottle in `libraryApps` (`data/service/app_mapper.dart`).
- **`AppChanges`** gains `String? backend`: null keeps it, and `auto` removes it.
- **`BottleRepositoryImpl.editApp`:**
  - after `engine.editApp`, it calls `engine.setBackend(home, name, changes.backend, exe: app.exe)`, but only when `changes.backend` is not null and differs from `programBackend`;
  - it reads the app's exe from `bottleApps`.
- **`EditAppState`** gains `String? backend`, starting from `app.backend ?? 'auto'`.
- **The dialog** (`app/presentation/library/widgets/edit_app_dialog.dart`):
  - a `SettingsPopup<String>` or dropdown "Graphics", offering `auto` plus `app.backendChoices`, with the names worded by `backendText`;
  - when the app's key starts with `steam:`, a caption under it: "Every Steam game of this bottle uses it".

## §3 · Headless

**Engine:** no change: `setSwitchOptions(headless:)` and `switchSettings(home).headless`.

**App:**
- `SwitchStatus` gains `@Default(true) bool headless`, filled in `switch_repository_impl.dart:50`.
- `SwitchRepository.setHeadless(bool)`, `SwitchEvent.setHeadless(bool)`, and a switch row under fullscreen in `switch_status_panel.dart:200`.

## §4 · Opt-in fixes

**The importer** (`tool/import_fixes.py`, `convert`):
- It counts the recipe's steps it skipped, and writes `"partial": true` only when there was one. The key is left out otherwise, so the other entries' lines stay the same.
- **Check:** the regenerated `fixes_data.dart` differs from today's only by added `"partial": true` keys.

**The engine** (`fixes.dart`):
- **`GameFix`:**
  - `partial = (json['partial'] ?? false) as bool`;
  - `bool get optInOffered => optIn && !partial`.
- **`List<FixStep> stepsFor({required bool optedIn})`:** `optIn && !(optedIn && optInOffered)` gives `[]`, and otherwise the applicable non-`ini` steps.
- **`active`** stays as `stepsFor(optedIn: false)`, so callers that don't care keep today's behavior.
- **`BottleSettings.optIn`** (`Set<String>`) is saved as a sorted list `optIn` when it is not empty, beside `configOff`.
- **`GamePlan`** gains `bool optIn`, true when the match's fix is offered and the key is in `optIn`. Its `env`, `overrides` and `registry` come from `stepsFor(optedIn: plan.optIn)`.
- **The launch:**
  - `openApp` passes `optIn: settings.optIn.contains(key)` to `_launchIn`;
  - `_launchIn` uses `fix?.stepsFor(optedIn: optIn)` (`engine.dart:409`), and so does `_applyFixRegistry`.
  - `needsLaunchEnv` takes the same flag (`apps.dart:487`).
- **`setGameOptIn(home, bottle, key, {required bool on})`:**
  - **Off** removes the key, then runs `reg delete` for each registry step of the fix, as `setGameConfig` off does.
  - **On** adds the key, after checking that the app's fix is offered; otherwise `BadChoice(ChoiceKind.fix, id)`.
  - An unknown key gives `AppNotFound`.
- **`setGameConfig` off** deletes the registry values of `stepsFor(optedIn: true)`, so a fix's opt-in values go too.
- **CLI:** `bodega game optin <bottle> <key> on|off`.
- **`game show`** prints `opt-in: on|off`, or `opt-in: not offered (partial)`.

**The app:**
- `GameConfig` gains `optIn` and `optInOffered`.
- `AppGame` gains `bool optInOn`.
- `GameRepository.setOptIn(bottle, key, on)` and `AppGamesEvent.setOptIn(key, on)`.
- **On the game row** (`games_section.dart`, `_GameRow`), when `config.optInOffered` and the configuration is on, a `SwitchListTile` titled "Optional fix", with the subtitle "It costs something: read the notes on the game's page".

## §5 · Hidden apps

**The engine** (`apps.dart`):
- **`hiddenApps(home, bottle)`:**
  - the apps found by shortcuts and Steam (`_shortcutApps`, `_steamGames`) whose key is in `store.hidden`;
  - in the same order `_appsIn` lists them, with the same `InstalledApp`.
- **`showApp(home, bottle, key)`:**
  - removes [key] from `store.hidden` and writes the store;
  - gives `AppNotFound(bottle, key)` when the key is not hidden.

**The app:**
- `BottleDetail` gains `@Default([]) List<HiddenApp> hiddenApps`, where `HiddenApp(key, title)`.
- `BottleRepository.showApp(name, key)` and `BottleDetailEvent.showApp(key)`.
- **In the Manage group** (`bottle_column.dart:772`):
  - a row "Removed apps (N)", shown only when N > 0, worded to match the menu's "Remove from bottle";
  - it opens `showHiddenAppsDialog`, which lists the titles, each with a Restore button;
  - Show runs the event and closes the dialog when the list is empty.

## §6 · Text (new ARB keys, with descriptions)

| Keys | Where they show |
|---|---|
| `bottleEnv`, `bottleEnvNone`, `bottleEnvCount` (plural), `bottleEnvEdit`, `bottleEnvDialogTitle`, `bottleEnvExplain` | the bottle's variables |
| `editAppBackend`, `editAppBackendSteamShared` | the edit dialog |
| `switchHeadless`, `switchHeadlessNote` | the Switch page |
| `gamesOptIn`, `gamesOptInNote` | the game row |
| `bottleHiddenApps` (plural count), `bottleHiddenAppsTitle`, `bottleHiddenAppsShow` | hidden apps |
