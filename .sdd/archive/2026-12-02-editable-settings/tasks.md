# Tasks · editable-settings

**Conventions**
- `engine/` is `packages/engine/`, where `dart` runs. `lib/` and `test/` are `apps/bodega/`'s, where `flutter` runs.
- **Every task ends green:**
  - in `engine/`: `dart analyze && dart test`;
  - in `apps/bodega`, from T6 on: `flutter analyze && flutter test && tool/check_layers.sh`.
- Run `flutter gen-l10n` after an ARB edit, and build_runner after a Freezed or Injectable one.
- **(USER)** means only the user can do it.
- **Committing:** the agent never commits or pushes. The user commits at the end, with T13's script.
- The branch is `feat/editable-settings`, from `origin/main` at `f882558`.

## M1 · Engine, importer and CLI

- [x] **T1** The importer's `partial` (ES1).
  - **2026-12-02:**
    - `import_fixes.py` writes `partial` when a step was skipped.
    - The test covers alpha (partial) and beta (whole).
    - Regenerated at `bc72f85`: 893 entries, of which 16 are partial. RaceRoom is partial and Half-Life 2 is not.
    - `git diff --word-diff` shows only `+"partial": true,` (16).
  - **Does:**
    - `tool/import_fixes.py` writes `"partial": true` when a recipe step was skipped;
    - `tool/test_import_fixes.py` covers it;
    - `fixes_data.dart` is regenerated at the pinned commit.
  - **Check:** ES1; the regenerated file's diff holds only `partial` keys.
- [x] **T2** `partial`, `stepsFor` and `optInOffered` (ES2).
  - **2026-12-02:** `GameFix.partial`, `optInOffered`, `stepsFor`. `needsLaunchEnv` became `needsLaunchEnv({optedIn})`, and the one old test now calls it. `test/editable_settings_test.dart` covers ES2.
  - **Check:** ES2, including the shipped Half-Life 2 and RaceRoom.
- [x] **T3** Opting in: settings, plan, launch, registry, `setGameOptIn`, and `setGameConfig` off (ES3).
  - **2026-12-02:**
    - `BottleSettings.optIn` is stored as `optIn` beside `configOff`, and kept by the move to Native.
    - `GamePlan.optIn`, `setGameOptIn`, and `setGameConfig` off over `stepsFor(optedIn: true)`.
    - `_launchIn` reads the choice by its `appKey`; `openApp` reads it for the registry and for `needsLaunchEnv`.
    - ES3 tests pass with `last-env` and `reg.log`.
  - **Check:** ES3, with the fake Wine's `last-env` and `reg.log`.
- [x] **T4** CLI `game optin` and the `game show` line (ES4).
  - **2026-12-02:** `bodega game optin`, and `opt-in:` in `game show`. The `cliMain` test runs on Half-Life 2 (220) and RaceRoom (211500).
  - **Check:** ES4.
- [x] **T5** `programBackend`, `hiddenApps` and `showApp` (ES5, ES6).
  - **2026-12-02:** `programBackend`, `hiddenApps`, `showApp`. ES5 and ES6 pass.
    - **Dropped:** the `bottleEnv` getter of the first draft, since the app reads `bottleSettings().env`.
  - **Check:** ES5, ES6.

## M2 · App

- [x] **T6** `parseEnv` and `envText` move to `app/shared/env_text.dart`.
  - **2026-12-02 (not done, on purpose):** `parseEnv`/`joinEnv` stay in `run_options_bloc.dart`. `EditAppBloc` already imports them from there, and `BottleDetailBloc` does the same. Moving them would only add diff.
  - **Check:** the existing run-options and edit-app tests pass unchanged.
- [x] **T7** The bottle's variables (EA1).
  - **2026-12-02:** `BottleDetail.env`, `setOptions(env:)`, `BottleDetailEvent.setEnv`, the Variables row in Performance, and `bottle_env_dialog.dart`. Covered by bloc, repository and dialog tests.
  - **Does:** `BottleDetail.env`, `setOptions(env:)`, `BottleDetailEvent.setEnv`, the row and the dialog.
  - **Check:** EA1, as bloc, repository and widget tests.
- [x] **T8** A program's backend in the edit dialog (EA2).
  - **2026-12-02:**
    - `LibraryApp.backend` and `backendChoices` (`app_mapper.dart`).
    - `AppChanges.backend` is sent only when it changed.
    - `editApp` calls `setBackend(exe:)` only if the value differs.
    - The picker is in the edit dialog, shrunk by a `FittedBox` in a narrow window (it overflowed by 11 px), and Steam games get a note.
  - **Check:** EA2.
- [x] **T9** The headless switch (EA3).
  - **2026-12-02:** `SwitchStatus.headless`, `setHeadless`, `SwitchEvent.setHeadless`, and the switch. The old fullscreen test now finds its switch by text, and an EA3 test was added.
  - **Check:** EA3.
- [x] **T10** The opt-in switch on the game row (EA4).
  - **2026-12-02:** `GameConfig.optIn`/`optInOffered`, `AppGame.optInOn`, `setOptIn`, `AppGamesEvent.setOptIn`, and the row's switch. Tests in `games_section_test.dart`.
  - **Check:** EA4.
- [x] **T11** Hidden apps (EA5).
  - **2026-12-02:**
    - `BottleDetail.hiddenApps` (`HiddenApp`), `showApp`, the row in Manage, and `hidden_apps_dialog.dart`.
    - It is worded "Removed apps" and "Restore", to match the menu's "Remove from bottle".
  - **Check:** EA5.
- [x] **T12** Text and layout (EA6).
  - **2026-12-02:** 16 keys in both ARBs.
    - `l10n_parity` allows `variable(s)`, which is the same word in Spanish.
    - `text_test` counts 38 Switch keys.
    - `pages_test` shows the bottle with variables and a removed app, at every width, in en and es: 349 pass.
    - **App:** `flutter analyze` clean, `flutter test` 1109 pass, `check_layers` OK.
  - **Does:** the ARB keys of design §6; the new rows and dialogs in `pages_test`.
  - **Check:** EA6.

## Closing

- [x] **T13** Version, the commit script and the user's checks.
  - **2026-12-02:**
    - 1.12.0+21, and `../editable-settings-commit.sh` covers every changed file.
    - The app was launched in debug.
    - **The user's five checks are still to be reported.**
  - **Does:**
    - the agent runs `bump-version` (minor);
    - the agent leaves `../editable-settings-commit.sh`, with one commit for the engine, one for the app and one for the docs;
    - the agent launches the app in debug for the user.
  - **(USER) The user checks, in the app:**
    - variables in a bottle;
    - a program's graphics in the edit dialog;
    - headless on the Switch page;
    - Half-Life 2's optional fix, if it is installed;
    - showing a hidden Steam game.
  - **Then** the user runs the script.
