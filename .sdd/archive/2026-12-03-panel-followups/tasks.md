# panel-followups: tasks

One branch, `feat/panel-followups`, from `docs/readme-onboarding` (PR #46). One commit per item, then the bump.

## Keys backup (KB)

- [x] T1 Engine: `installSwitchKeys` renames to `.bak` and returns `{copied, kept}`; CLI prints both; tests KB1.
- [x] T2 App: repository, bloc and `switchKeysKept` (en/es); bloc and widget tests KB2.
- [x] T3 Rules and docs: CLAUDE.md, SN21, README, `docs/what-bodega-touches.md` (KB3).

## Engine move (EM)

- [x] T4 Engine: `moveBottle(to:)`, with `moveToNative` as a wrapper; carry `native`, `hidden`, `offLibrary` and `edits`; catalog sync; CLI `rosetta-move`; tests EM1, EM2, EM4.
- [x] T5 App: repository `moveTo`, bloc `moveTo(RuntimeKind)`, the column button and confirm with ARM64 apps; ARB en/es; bloc, widget and `pages_test` tests (EM3).
- [x] T6 Real check in a temporary `BODEGA_HOME`, headless (EM5). README (EM6).

## Games list (GL)

- [x] T7 Engine: `gamesMarkdown()`, CLI `fix markdown`, rendering tests GL1–GL3, with the ARB words test.
- [x] T8 `docs/games.md` generated; `games_list_test.dart` (GL4); README link (GL5).

## Plain words (PW)

- [x] T9 ARB keys and `backendPlainText` (PW1–PW4 texts); text tests.
- [x] T10 Widgets: Library, New bottle, catalog detail, pickers, and the Advanced section (PW1–PW5). Update the tests that pin old texts; `pages_test` at all widths.

## Signed updates (SU)

- [x] T11 Engine: `opensslTool` and `verifySignature`; tests with a key made in the test, plus a LibreSSL run (SU1).
- [x] T12 App: the update repository checks the signature; three new `AppError`s worded en/es; tests with a signed fixture (SU2).
- [x] T13 USER: create the key pair and set the secret (the three commands in design §2). Agents only read `packaging/release-key.pub`.
- [x] T14 `releasePublicKey` equals `packaging/release-key.pub`, with its test (SU3). CI signing step in both workflows (SU4). Docs (SU5). The SU6 grep.

## Delivery

- [x] T15 `tool/version.sh bump minor`: no change, 1.14.0 is unreleased since v1.13.0 and already covers a minor (`check` OK).
  - Full run: app analyze, test and `check_layers`; engine analyze and test; `pubspec.lock` restored.
- [ ] T16 USER: try the reverse move and the keys backup in the app; approve commit, push and PR.
