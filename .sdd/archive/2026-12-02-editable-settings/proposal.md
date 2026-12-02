# Proposal · Editable settings

## Decisions approved on 2026-12-02

The user approved the exploration's recommendations:

1. **The bottle's variables:** a "Variables" row in the bottle's settings opens a dialog with the same `NAME=value` text field that the edit dialog has.
2. **A program's backend:**
   - It is chosen in the edit dialog, from "Automatic" and the backends installed for the bottle's runtime.
   - A Steam game says that every Steam game of the bottle shares it.
   - The bottle's exception list keeps its remove button.
3. **Headless:** a switch beside "Fullscreen" on the Switch page, on by default as today.
4. **Opt-in fixes:**
   - A switch on the installed game row turns one on, with the entry's note.
   - It is offered only for an entry whose steps all made it through the importer.
   - The importer marks the others `partial`, so RaceRoom's opt-in is not offered until its DLL copy can be applied. Today that leaves only Half-Life 2.
5. **Hidden apps:** a "Hidden apps (N)" row on the bottle's page lists the found apps that are hidden, each with a Show button.

## Why

Bodega already applies these settings, or could, but the app gives no way to see or change them:
- **The bottle's variables** reach every launch, and only code can set them.
- **A program's backend** can be removed in the app, but only the catalog or the CLI creates one.
- **Headless** is CLI only.
- **Opt-in fixes** can be turned on nowhere.
- **A hidden Steam game** can never come back.

## What

**Engine**
- **`programBackend(home, bottle, exe)`:** the program's exception, or null.
- **Opt-in fixes:**
  - `BottleSettings.optIn`, a set of app keys, as `configOff` is;
  - `setGameOptIn(home, bottle, key, {required bool on})`;
  - `GameFix.partial`;
  - `GameFix.stepsFor({required bool optedIn})`;
  - `GamePlan` says whether the opt-in is offered and on;
  - the launch, `setGameConfig` and the registry use the same steps;
  - CLI: `bodega game optin <bottle> <key> on|off`.
- **Hidden apps:** `hiddenApps(home, bottle)` and `showApp(home, bottle, key)`.
- **`tool/import_fixes.py`:**
  - it writes `"partial": true` for an entry whose recipe had a step it could not keep;
  - `fixes_data.dart` is regenerated at the same pinned commit;
  - only those entries change.

**App**
- **Bottle variables:**
  - `BottleDetail.env`;
  - `setOptions(env:)`;
  - a "Variables" row and its dialog;
  - `parseEnv`/`envText` move to `app/shared/env_text.dart`, so two blocs share them.
- **Program backend:**
  - `LibraryApp.backend` and `backendChoices`;
  - `AppChanges.backend`;
  - a picker in the edit dialog;
  - `BottleRepository.editApp` also sets the exception when it changed.
- **Headless:** `SwitchStatus.headless`, `SwitchRepository.setHeadless`, `SwitchEvent.setHeadless`, and the switch.
- **Opt-in:** `GameConfig.optIn`, `AppGame.optIn`, `GameRepository.setOptIn`, `AppGamesEvent.setOptIn`, and the switch on the game row.
- **Hidden apps:** `BottleDetail.hiddenApps`, `BottleRepository.showApp`, `BottleDetailEvent.showApp`, and the row and its dialog.
- **Text:** new ARB keys, in English and Spanish.

## Out of scope

- A CLI for the bottle's variables or for hidden apps. The app is where users meet them.
- Applying RaceRoom's DLL copy. That needs a new kind of fix step.
- Moving a bottle back from the Native engine to the Rosetta one, and the Linux-only GPU and GameMode options. Both are by design.
- Unhiding a program the user added. Hiding forgets it, and adding it again brings it back, as today.

## Impact

- **Engine:**
  - `backends.dart`: `optIn` in the settings, and `programBackend`;
  - `fixes.dart`: `partial`, `stepsFor`, `setGameOptIn`, and `GamePlan.optIn`;
  - `engine.dart` and `apps.dart`: the launch's steps, and `hiddenApps`/`showApp`;
  - `bin/bodega.dart`: `game optin`;
  - `fixes_data.dart`: regenerated;
  - `tool/import_fixes.py` and `tool/test_import_fixes.py`;
  - tests.
- **App:**
  - the entities `bottle_detail`, `library_app`, `app_changes`, `game`, and the Switch status;
  - the repositories for bottles, games and Switch;
  - the blocs for bottle detail, edit app, app games and Switch;
  - the widgets `bottle_column`, `edit_app_dialog`, `games_section` and `switch_status_panel`, plus two small dialogs;
  - the ARBs;
  - tests, `pages_test` included.
- **Version:** minor, 1.11.0 → 1.12.0. If PR #31 lands first and takes 1.12.0, this one takes 1.13.0 at commit time.
- **Behavior:** a launch changes only where the user sets something. A game with no opt-in, and a bottle with no variables, run as before.

## Risks

- **Half-Life 2's opt-in** costs about a fifth of the frame rate. The switch shows the entry's note, which says so.
- **A wrong variable** can break a bottle's games. The dialog says the variables reach every program of the bottle, and removing them restores it.
- **Steam's shared exception** could surprise the user, so the edit dialog says that every Steam game of the bottle shares it.
- **Regenerating `fixes_data.dart`** downloads highball-db at its pinned commit. The diff is checked to touch only `partial`.
