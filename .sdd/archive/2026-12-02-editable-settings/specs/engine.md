# Spec · Engine, importer and CLI

Requirements ES1..ES6 cover `design.md` §1, §2, §4 and §5.

**Conventions:**
- `engine/` is `packages/engine/`.
- Tests use the temporary home, the fake runtime and the bottle `b` of `engine/test/fixes_test.dart`.
- Steam app 9 is the test game, built with that file's `fixes()`/`bodegas()` helpers.

## ES1 · The importer marks partial entries

`tool/import_fixes.py` shall write `"partial": true` for an entry whose recipe had a step it skipped, and leave the key out otherwise.

- **Given** the small source tree of `tool/test_import_fixes.py`, plus a recipe with a `registry` step and a step of an unknown type, **then**:
  - that entry has `"partial": true`;
  - an entry whose steps were all kept has no `partial` key.
- **Given** a run at the pinned commit, **then** `git diff --word-diff packages/engine/lib/fixes_data.dart` shows only added `"partial": true` keys, and `raceroom-racing-experience` is among them.
- **Check:** `python3 -I tool/test_import_fixes.py`.

## ES2 · Which steps run

`GameFix.stepsFor` shall run an opt-in fix's steps only when it is offered and opted in.

- **Given** an opt-in fix with an env step, **then**:
  - `stepsFor(optedIn: false)` is empty;
  - `stepsFor(optedIn: true)` holds the step;
  - `active` is empty.
- **Given** the same fix with `partial: true`, **then**:
  - `stepsFor(optedIn: true)` is empty;
  - `optInOffered` is false.
- **Given** a fix that is not opt-in, **then** `stepsFor` returns its steps either way, as `active` does today.
- **Given** `half-life-2` in the shipped data, **then** `optInOffered` is true. **Given** `raceroom-racing-experience`, it is false.

## ES3 · Opting in

`setGameOptIn` shall store the choice per app, and the launch and the plan shall follow it.

- **Given** bottle `b` with Steam app 9 matching an opt-in fix that has a registry step and an env step, **when** `setGameOptIn(home, 'b', 'steam:9', on: true)` runs, **then**:
  - `settings.json` holds `"optIn": ["steam:9"]`;
  - `gamePlan(...).optIn` is true;
  - its `registry` and `env` hold the steps;
  - a launch's `last-env` has the variable, and `reg.log` has the value.
- **When** `on: false` then runs, **then**:
  - `optIn` is gone from `settings.json`;
  - the fake `reg.log` shows a `reg delete` of the step's value;
  - the next launch's `last-env` lacks the variable.
- **Given** a fix that is not offered (not opt-in, or partial), **then** `on: true` throws `BadChoice` with kind `fix`.
- **Given** an unknown key, **then** it throws `AppNotFound`.
- **Given** `setGameConfig(..., on: false)` on an app that opted in, **then** the opt-in registry values are deleted too.

## ES4 · CLI

- **`bodega game optin b steam:9 on`** exits 0 and prints the new state. `bodega game show b steam:9` prints `opt-in: on`.
- **For a game whose fix is partial,** `game show` prints `opt-in: not offered (partial)`.
- **Check:** `cliMain` in `fixes_test.dart`, on the Mac.

## ES5 · A program's backend

`programBackend` shall read a program's exception.

- **Given** `setBackend(home, 'b', 'dxmt', exe: 'Game.EXE')`, **then** `programBackend(home, 'b', r'C:\x\game.exe') == 'dxmt'`.
- **After** `setBackend(home, 'b', 'auto', exe: 'game.exe')`, **then** it is null.
- **Given** a program with no exception, **then** it is null.

## ES6 · Hidden apps

`hiddenApps` and `showApp` shall bring a hidden found app back.

- **Given** bottle `b` with Steam app 9 found, **when** `hideApp(home, 'b', 'steam:9')` runs, **then**:
  - `bottleApps` lacks it;
  - `hiddenApps(home, 'b')` holds it, with its title.
- **When** `showApp(home, 'b', 'steam:9')` then runs, **then** `bottleApps` holds it again and `hiddenApps` is empty.
- **Given** a key that is not hidden, **then** `showApp` throws `AppNotFound`.
- **Given** a hidden program the user added, **then** it is not in `hiddenApps`, because it was forgotten.
