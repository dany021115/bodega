# panel-followups: design

## 1. Games list

- **Engine:**
  - `String gamesMarkdown()` in `packages/engine/lib/fixes.dart` renders `gameFixes()` sorted by title, without case.
  - CLI: `bodega fix markdown` prints it.
  - Regenerate with `dart run bin/bodega.dart fix markdown > ../../docs/games.md` from `packages/engine`.
- **Words:** the app's English words, copied, since the engine has no ARBs.
  - Rating: Works / Playable / Broken / Blocked / No reports.
  - Status: Tested on Bodega / Community / Won't run.
  - Anti-cheat: "{names}: online play won't work" for `blocked`, "may not work" for `warning`.
  - A test compares each word with the ARB's English value, so the two can't drift.
- **Page:**
  - **Intro:**
    - the source and commit (`fixesCommit`) with credit;
    - a legend;
    - "Ratings come from Highball's players, on other Wine builds than Bodega's", as the app says;
    - "Use your browser's find (⌘F) to search."
  - **Table:** `| Game | Rating | Status | Anti-cheat | Reports | Mac version |`. A game with a Steam id links to its Steam store page. The pipe character is escaped in titles.
- **Freshness:** `packages/engine/test/games_list_test.dart` asserts that `docs/games.md` equals `gamesMarkdown()`, and its failure message names the regenerate command.

## 2. Signed updates

- **Key:** ECDSA P-256 (prime256v1), PEM.
  - The public key is in `packaging/release-key.pub`, and the same text is the constant `releasePublicKey` in `apps/bodega/lib/data/repository/update_repository_impl.dart`.
  - A test asserts that the two are equal.
- **Engine:**
  - `HostPlatform.opensslTool`: `/usr/bin/openssl` on the Mac; `openssl` from `PATH` on Linux, null if missing.
  - `Future<bool> verifySignature(String file, String signature, String publicKeyPem)`:
    1. writes the key to a temporary file;
    2. runs `openssl dgst -sha256 -verify <key> -signature <sig> <file>`;
    3. exit 0 means true, exit 1 means false, anything else throws `ProcessFailed`.
  - No `openssl` → `NotAvailable('openssl', host)`.
- **App:** `UpdateRepositoryImpl.download`:
  1. fetches the sums file **as bytes**, saved to a temporary folder that is deleted afterwards (so a refusal leaves `downloads/` absent, as A4's test expects);
  2. fetches `<sums>.sig`, the release asset, as bytes;
  3. `engine.verifySignature`;
  4. only then reads the hash and downloads the installer.
  - New `AppError`s, each worded in `error_text.dart`:
    - `updateNoSignature(name)`: the asset is missing;
    - `updateBadSignature(name)`: the check fails;
    - `updateNoOpenssl`: Linux without `openssl`; the page then shows the release link, as an uninstallable update does today.
- **CI:** in both release workflows, after the sums step:

  ```
  printf '%s\n' "$RELEASE_SIGNING_KEY" > "$RUNNER_TEMP/key.pem"
  openssl dgst -sha256 -sign "$RUNNER_TEMP/key.pem" -out dist/SHA256SUMS-<os>.sig dist/SHA256SUMS-<os>
  rm -f "$RUNNER_TEMP/key.pem"
  openssl dgst -sha256 -verify packaging/release-key.pub -signature dist/SHA256SUMS-<os>.sig dist/SHA256SUMS-<os>
  ```

  - The step fails if the secret is empty.
  - `dist/*` already uploads the `.sig`, and the bodega-releases bridge copies it too, which does no harm.
- **The user's commands:**
  - `openssl ecparam -name prime256v1 -genkey -noout -out ~/bodega-release-key.pem`
  - `openssl ec -in ~/bodega-release-key.pem -pubout -out packaging/release-key.pub`
  - `gh secret set RELEASE_SIGNING_KEY < ~/bodega-release-key.pem`
  - Then a backup of `~/bodega-release-key.pem` somewhere safe: losing it means a new key, and installed apps would refuse every update until reinstalled by hand.
  - Agents never read the private key.

## 3. Keys backup

- **In `installSwitchKeys`:**
  - before each copy whose target exists, rename the target to `<name>.<stamp>.bak` (`stamp` = `yyyyMMdd-HHmmss`, local time);
  - if that name exists too, `-2`, `-3` and so on are added.
  - Rename, not copy: nothing is read.
- **Return value:** a record, `({List<String> copied, List<String> kept})`, where `kept` names the backups.
- **Callers:**
  - The CLI prints both lists.
  - The app adds a second line, `switchKeysKept` "The keys file that was there is kept as {file}." (plural form), under `switchKeysAdded`.
- **Rules:** `.claude/CLAUDE.md:84` and switch-support SN21 gain: "A keys file already there is renamed, as it is, to `<name>.<stamp>.bak` beside it before Bodega copies the new one (the user's decision of 2026-12-03)."

## 4. Move to the other engine

- **Engine:**
  - `moveBottle(home, name, {required RuntimeKind to, onStep})` is `moveToNative`'s body, made general:
    - the temporary suffix is `-native` or `-rosetta`;
    - `kept()` checks `backendNamesFor(to)`;
    - for `to == bodega`, a backend whose layer is not installed falls to `auto`.
  - `moveToNative(home, name, {onStep}) => moveBottle(home, name, to: RuntimeKind.mach9, onStep: onStep)`.
  - **Carried in both directions** (the fix): `native` (per-app Native options), `hidden` and `offLibrary` in `apps.json`, and `edits`. `native` is kept even on Rosetta, unused, so a move back finds it.
  - **Catalog settings:** after a move to Rosetta, a bottle whose `apps.json` lists a catalog app with a bottle-level `sync` gets that sync, as a fresh install would (Steam → `none`).
  - **`NativeMoveStep`** keeps its name and values; its doc says it serves both moves (ponytail: a rename touches 12 places for no behaviour).
- **CLI:** `bodega rosetta-move <bottle>`, beside `native-move`.
- **App:**
  - the repository's `moveTo(name, RuntimeKind to, onStep)` replaces `moveToNative`;
  - the bloc's `BottleDetailEvent.moveTo(RuntimeKind)`;
  - the column shows "Move to the Native engine…" or "Move to the Rosetta engine…" by the bottle's engine.
  - **The confirm names what changes:**
    - the registry and the runtimes don't move;
    - for Rosetta, also the apps that need the Native engine, by name (from `appArm64NeedsNative`'s source).
  - **After it**, the runtimes to install again show as today.

## 5. Plain words

- **New ARB keys (en/es), with the place each one shows:**

  | Key | Text | Where |
  |---|---|---|
  | `bottleExplained` | "A bottle is a mini Windows for your games: each has its own settings, and you can have several." | Under the empty Library's message, and as the New bottle dialog's subtitle, replacing `newBottleSubtitle` |
  | `engineExplained` | "The engine runs Windows games on your Mac: Rosetta is Bodega's own, and Native uses less of the processor. You can move a bottle to the other engine later. dxvk and D3DMetal work only with Rosetta." ("Rosetta runs everything" was dropped: not proven) | Under New bottle's engine choice, replacing `newBottleNativeHint` and its half-wrong "A bottle keeps its engine." |
  | `graphicsExplained` | "Graphics turns a game's DirectX into what your computer draws with." No word on Automatic: the run options' picker has none, and the app runs on Linux too | Under each Graphics picker: new bottle, bottle, edit app, run options |
  | `catalogSyncExplained` | "Sync: how Windows programs wait for each other." | Under the catalog's "Sync: {sync}" |

- **Plain names:** `backendPlainText(code)` in `app/shared/text/backend_text.dart`, a String-keyed table with a default.

  | Code | Plain name |
  |---|---|
  | `wine` | "Wine's own" |
  | `dxmt` | "DirectX 10–11 on Metal" |
  | `dxvk` | "DirectX on Vulkan": 10–11 on the Mac, 8–12 on Linux |
  | `dxvk9` | "DirectX 9 on Vulkan" |
  | `d3dmetal` | "Apple's, DirectX 11–12" |
  | `mtld3d` | "DirectX 8–9 on Metal" (DirectX 8 from Mach9 0.7.0 on, MG1) |
  | anything else | the code alone |

  - Pickers and chips show `<code> · <plain name>`.
  - The ARB keys `backendPlain*` carry these names in en/es. The codes stay, for tests and docs.
- **Advanced:**
  - In the bottle's Settings, AVX, DLSS, Metal 4, async shaders and the sync row move into a `CollapsibleSection` "Advanced", collapsed by default.
  - Its state is remembered as the other sections' is.
  - What stays visible: graphics, Windows version, user name, Retina.
