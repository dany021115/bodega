# Spec · app

Requirements SS5..SS13. `lib/` and `test/` are under `apps/bodega/`, where the app's commands run. "The fake Mac" is `test/data/switch_repository_test.dart`'s (switch-support SA4): `MacEmulators(root: <tmp>, …)` with the repository's `environment` `{'HOME': '<tmp>/home'}`. `<dl>` is `<tmp>/home/Downloads`. Fixtures follow switch-support's: the emulator `Ryubing`, its app `Ryujinx.app`.

## SS5 · The repository finds the keys

`SwitchRepository` shall gain `Future<Either<AppError, String?>> findKeys()`. `SwitchRepositoryImpl` runs `engine.findSwitchKeys('<HOME>/Downloads')` through `repositoryCall`, `<HOME>` taken from its `environment`, never from the process.
- **Given** the fake Mac and `<dl>/keys/prod.keys`, **then** `findKeys()` is `Right('<dl>/keys')`; with nothing, `Right(null)`.

## SS6 · The state carries the found folder

`SwitchState` shall gain `String? keysFolder`: a folder Bodega found that holds a `prod.keys`, while the keys are missing; null otherwise.
- `load`: after the status, when the status says the keys are missing, it calls `findKeys` and sets `keysFolder`; when they are there, it sets null. A `Left` from `findKeys` sets null and no error: a failed look is the same as nothing found.
- `installKeys`: once the copy succeeds and the status is read again, `keysFolder` is null.
- **Given** a status with `keys: false` and `findKeys` giving `/d/keys`, **when** `load` runs, **then** the state has `keysFolder: '/d/keys'`; with `keys: true`, `findKeys` is never called and `keysFolder` is null.
- **Given** `keysFolder: '/d/keys'`, **when** `installKeys(['/d/keys'])` succeeds, **then** `keysFolder` is null and the `keysAdded` notice is set, as today.

## SS7 · `poll`: looking again, quietly

`SwitchEvent.poll()` shall look again for what is missing, at the least cost:
- no status yet, or nothing missing (emulator, keys and firmware all there): nothing;
- no emulator: read the status again, and `findKeys` when the keys are missing;
- the emulator found, the keys missing: `findKeys` only, with no status read, so no `plutil` or `xattr` runs;
- the emulator and the keys there, the firmware missing: nothing (coming back to the front reads it, `switch_page.dart:40-56`).

A poll never sets `error` and never sets a notice; a `Left` keeps the state as it was. It emits only when something changed. A poll that arrives while another runs is dropped.
- **Given** a status with no install, **when** `poll` runs and the status now has one, **then** the state has the new status, and `games()` and `running()` are not called.
- **Given** a status with an install and `keys: false`, **when** `poll` runs, **then** `status()` is not called and `findKeys()` is, once.
- **Given** everything found, **when** `poll` runs, **then** the repository is not called.
- **Given** `status()` failing, **when** `poll` runs, **then** the state is unchanged, `error` included.

## SS8 · The page polls while it shows

`SwitchPage` shall add `poll` every 3 s from `initState`, with a `Timer.periodic` it cancels in `dispose`. The bloc decides whether there is anything to do (SS7). The reload on coming back to the front stays.
- **Given** the page pumped, **when** 3 s pass, **then** one `poll` was added; after 9 s, three; **when** the page is gone and 3 s more pass, **then** no more.

## SS9 · The checklist

The status panel's three chips and step buttons shall become `widgets/switch_setup_steps.dart`, a list titled "Set up Switch" (`switchSetupTitle`) with four steps in this order:

| # | Title | Done when | While current: what it shows |
|---|---|---|---|
| 1 | `switchStepEmulator(name)` | an install is found | `switchEmulatorMissing(name)`; "Download Ryubing" (filled, opens `page`); "Choose Ryubing…"; `switchAfterDownload(app)` |
| 2 | `switchStepKeys` | `keys` | with `keysFolder`: `switchKeysFound(folder)`, "Use these keys" (filled, adds `installKeys([folder])`) and "Add keys…"; without it: "Add keys…" (filled) and `switchKeysHelp(name)` |
| 3 | `switchStepFirmware` | `firmware` | "Install firmware…" and `switchFirmwareHelp(name)` |
| 4 | `switchStepGames` | the list holds a game | "Add games" (`AddGamesButton`) and `switchGamesHelp` |

- **States:** each step is done, current or to do. The current step is the first one not done. Only it shows its actions and help. A done step shows one line of detail: step 1 `switchEmulatorFound` or `switchEmulatorFoundNoVersion`, step 2 `switchKeys(name, 'found')`, step 3 `switchFirmware(name, 'found')`, step 4 nothing.
- **Look:** a done step has a green check; the current one, its number in the accent colour; one to do, its number in grey. Titles of steps to do are in the secondary text colour.
- **"Choose Ryubing…"** shows on step 1 while it is current, and under step 1's detail while the install in use is the pick, as today.
- **Ready:** when steps 1 to 3 are done and the list holds a game, the list is replaced by one line, `switchReady(name)`, with a green check, and step 1's detail under it.
- **Also shown:** the quarantine notes, as today. `switchNativeNoSteps` while steps 1–3 are not all done and the list holds a native game. "Check again" as a text button while steps 1–3 are not all done. The full screen and headless switches below everything, as today.
- **Accessibility:** the title is a header. Each step is one node whose label is `switchStepState(title, state)`, with its icon excluded. Its actions are their own buttons, named by their text.
- **No status yet:** only "Check again" and the quarantine notes, as today.

Scenarios (each with the `en` texts):
- **Given** no install, no keys, no firmware, no games, **then** step 1 is current with "Download Ryubing" and "Choose Ryubing…", steps 2–4 show no button, and the text does not contain "Check again" inside `switchAfterDownload`.
- **Given** an install, no keys, `keysFolder: '/d/keys'`, **then** step 1 shows its detail, step 2 shows `switchKeysFound('/d/keys')` and "Use these keys"; tapping it adds `installKeys(['/d/keys'])`.
- **Given** an install and keys, no firmware, **then** step 3 is current with "Install firmware…".
- **Given** all three found and no games, **then** step 4 is current with "Add games".
- **Given** all three found and one game, **then** `switchReady('Ryubing')` shows, no step title shows, and "Check again" does not.
- **Given** a picked install, **then** "Choose Ryubing…" shows under step 1's detail.
- **Given** the semantics tree, **then** step 2's node reads `switchStepState('Add the keys', 'current')`, and `expectNamedTapTargets` passes.

## SS10 · Texts

New keys, in `app_en.arb` with a description each, and in `app_es.arb`:

| Key | en | es |
|---|---|---|
| `switchSetupTitle` | Set up Switch | Configurar Switch |
| `switchStepEmulator` | Install {name} | Instala {name} |
| `switchStepKeys` | Add the keys | Agrega las claves |
| `switchStepFirmware` | Install the firmware | Instala el firmware |
| `switchStepGames` | Add your games | Agrega tus juegos |
| `switchStepState` | {step}: {state, select, done{done} current{to do now} other{waiting}} | {step}: {state, select, done{hecho} current{ahora} other{pendiente}} |
| `switchKeysFound` | Bodega found prod.keys in {folder}. | Bodega encontró prod.keys en {folder}. |
| `switchUseFoundKeys` | Use these keys | Usar estas claves |
| `switchGamesHelp` | Add your game files, or a folder that has them. | Agrega los archivos de tus juegos, o una carpeta que los tenga. |
| `switchReady` | Ready: {name} has its keys and firmware. | Listo: {name} tiene sus claves y su firmware. |
| `switchNativeNoSteps` | Native games play without these steps. | Los juegos nativos se abren sin estos pasos. |

Changed:

| Key | en | es |
|---|---|---|
| `switchAfterDownload` | Open the file you downloaded and put {app} in Applications: Bodega sees it by itself. | Abre el archivo que descargaste y pon {app} en Aplicaciones: Bodega lo ve solo. |
| `switchKeysHelp` | {name} needs the keys of your own Switch (prod.keys). Put them in Downloads and Bodega finds them, or click Add keys… and pick them: Bodega puts them where {name} reads them. | {name} necesita las claves de tu propia Switch (prod.keys). Ponlas en Descargas y Bodega las encuentra, o haz clic en Agregar claves… y elígelas: Bodega las pone donde {name} las lee. |

- `switchAfterDownload` drops its `name` placeholder: the text no longer names the emulator.
- No text says where or how to get the emulator, keys, firmware or games (`.claude/CLAUDE.md`, "Guides"). `text_test.dart`'s guide scan lets "Downloads", the Mac's folder, through, and still catches "download" elsewhere.
- `test/l10n_parity_test.dart` and `switch_links_test.dart` pass. `text_test.dart` checks that `switchAfterDownload` holds no `commonCheckAgain` in either language, and that `switchKeysHelp` names `switchAddKeys`.

## SS11 · Every screen still fits

`test/app/pages_test.dart` shall render the Switch page with four statuses, at 720, 801, 1150 and 1921 px, in `en` and `es`: nothing found; the emulator found and `keysFolder` set to a long path; all three found and no games; ready. Nothing overflows, and `expectNamedTapTargets` passes.

## SS12 · Nothing else moves

- The app's Switch code still runs no tool and reads no file (switch-support SA20): the search is in the engine.
- `checkSwitch`, `installSwitchKeys`, `installSwitchFirmware`, the CLI and the launch do not change.
- The Switch page still reads the app-wide `SwitchBloc` and provides none.

## SS13 · (USER) On the real Mac

Only the user can check it, with their own Ryubing and keys:
- With `Ryujinx.app` moved out of Applications while Bodega shows the Switch page, step 1 becomes current within 3 s; moved back, it ticks within 3 s, with no click.
- With the keys missing and their own `prod.keys` put in Downloads (or in a folder inside it), step 2 shows that folder within 3 s; "Use these keys" ticks it and step 3 becomes current. If macOS asks for Downloads, its prompt names the Switch keys.
- The results go in `.sdd/switch-setup/verify.md`.
