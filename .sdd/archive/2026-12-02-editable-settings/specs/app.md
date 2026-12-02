# Spec · App

Requirements EA1..EA6 cover `design.md` §1–§6.

**Conventions:**
- `lib/` and `test/` are `apps/bodega/`'s.
- Blocs are tested with `bloc_test` and mocked repositories.
- Repositories are tested against a temporary home (`test/data/_home.dart`).
- Widgets are tested through `wrapApp`.
- New rows and dialogs go in `test/app/pages_test.dart`, at its widths, in `en` and `es`.

## EA1 · The bottle's variables

- **Given** a bottle with the variables `A=1` and `B=2`, **then** its settings show "Variables" with "2 variables". **With none,** they show "None".
- **When** the user opens the dialog, **then** the field holds `A=1` and `B=2`, one per line.
- **When** the user saves `A=3`, **then** `setOptions(name, env: {'A': '3'})` runs and the detail reloads.
- **When** the user saves `bad line`, **then** the state holds `AppError.badEnvLine(1, 'bad line')`, and nothing is saved.
- **When** the user saves an empty field, **then** `setOptions(env: {})` runs.
- **Repository check:** after `setOptions(env: {'A': '1'})`, `detail(name).env == {'A': '1'}`.

## EA2 · A program's backend

- **Given** an app whose program has the exception `dxmt`, **then** the edit dialog's Graphics picker shows `dxmt`. **With no exception,** it shows Automatic.
- **Then** the picker offers Automatic plus the backends installed for the bottle's runtime.
- **When** the user picks `d3dmetal` and saves, **then** the repository's `editApp` gets `AppChanges(backend: 'd3dmetal')`, and the bottle's exceptions list `game.exe → d3dmetal`.
- **When** the user picks Automatic and saves, **then** the exception is removed.
- **When** the user saves without touching the picker, **then** `setBackend` is not called.
- **Given** a Steam game, **then** the dialog says every Steam game of the bottle uses it.
- **Repository check:** this runs against a temporary home with a real `settings.json`.

## EA3 · Headless

- **Given** `switchSettings.headless == true`, **then** the Switch page's headless switch is on.
- **When** the user turns it off, **then** `SwitchRepository.setHeadless(false)` runs, and the status reloads with it off.
- **Repository check:** after `setHeadless(false)`, `switchSettings(home).headless` is false.

## EA4 · Opt-in fixes

- **Given** an installed game whose fix is offered and whose configuration is on, **then** its row shows the "Optional fix" switch, off.
- **When** the user turns it on, **then** `GameRepository.setOptIn(bottle, key, true)` runs, and the row reloads with it on.
- **Given** a fix that is not opt-in or is partial, or a configuration that is off, **then** there is no switch.

## EA5 · Hidden apps

- **Given** a bottle with one hidden found app, **then** the Manage group shows "1 removed app". **With none,** there is no row.
- **When** the user opens it and taps Restore, **then** `BottleRepository.showApp(name, key)` runs and the detail reloads.

## EA6 · Text and checks

- Every new key is in `app_en.arb`, with its description, and in `app_es.arb`.
- **The new rows and dialogs fit** in `pages_test.dart` at the widths it checks, in `en` and `es`.
- **Check:** `flutter analyze && flutter test && tool/check_layers.sh` pass.
