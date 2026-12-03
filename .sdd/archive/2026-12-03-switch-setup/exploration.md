# Exploration · switch-setup

## The problem

**Source:** the user, testing 1.14.0 on 2026-12-03: they did not know how to set up the Switch page, and want the app to do it by itself instead of the user. Of the options offered they chose **A**, **B** and **D**, and not **C** (finding the firmware), with sdd:

| Option | What it is |
|---|---|
| A | The emulator step ticks itself as soon as the emulator is in Applications, with no "Check again" |
| B | Bodega finds `prod.keys` by name in Downloads and offers to use it, in one click |
| D | A guided "Set up Switch" checklist whose steps tick themselves and lead to the next one |

**What cannot change** (legal and the repo's lines, below): the user still downloads the emulator from its official page and brings their own keys and firmware. Bodega never downloads any of them, and no text says how to get them.

## What the page asks today

Four steps, all by hand (`apps/bodega/lib/app/presentation/switch/widgets/switch_status_panel.dart`):

1. **Emulator:** "Download Ryubing" opens its official page (`:162-167`). Then `switchAfterDownload` (`:182-188`) asks the user to put `Ryujinx.app` in Applications and click "Check again" (`:176-180`).
2. **Keys:** "Add keys…" opens a file picker (`:55-62`, `:168-173`); `switchKeysHelp` says they come from the user's own console.
3. **Firmware:** "Install firmware…" (`install_firmware_button.dart`) hands the pick to the emulator's own installer, which asks in its window.
4. **Games:** "Add games" in the page's header (`switch_page.dart:134`, `:142`).

The state shows as three chips, green or amber (`_rows`, `:65-92`), and the buttons appear one step at a time (`noKeys`, `noFirmware`, `:138-145`). The games step is not part of the panel.

## The code involved

**Engine** (`packages/engine/lib/switch.dart`)
- `checkSwitch` (`:354-385`) only stats paths. `find` looks for `Ryujinx.app` in `/Applications`, then `~/Applications`, then the pick (`:1176-1205`); `confirm` runs `plutil` twice and `xattr` once per candidate that has an `Info.plist` (`:1209-1232`).
- `installSwitchKeys(home, sources, env)` (`:455-492`) copies `.keys` files as they are; a folder source gives its `.keys` files, one level only. `_isKeys` (`:494`). It works with no emulator installed: it then writes into the default data folder.
- `installSwitchFirmware` (`:504-543`).
- Mac only: `LinuxEmulators` is the "not yet" stub (`:1318-1354`).

**Data** (`apps/bodega/lib/data/repository/switch_repository_impl.dart`)
- `status()` (`:30-54`), `installKeys` (`:120-123`), the `environment` seam whose `HOME` tests set (`:24-27`).

**Bloc** (`apps/bodega/lib/app/bloc/switch/`)
- App-wide `SwitchBloc` (`main.dart:67`). `load` (`switch_bloc.dart:43-69`), `installKeys` (`:134-156`), `installFirmware` (`:160-170`). State: `switch_state.dart`.

**Page**
- `SwitchPage` already reloads when Bodega comes back to the front while something is missing (`switch_page.dart:40-56`). So A half exists: it works when the user leaves Bodega and returns, but not while Bodega stays in front (a Finder window beside it), and the text still asks for "Check again".

**The precedent: D3DMetal** (`packages/engine/lib/backends.dart:85-98`, `backends_bloc.dart:143-165`)
- `findGptkDmg(version, dir)` lists a folder for a file by name; the repository passes `$HOME/Downloads` (`backend_repository_impl.dart:221-226`).
- After the page opens Apple's download, the bloc looks again every 3 s and installs the dmg by itself.
- The first read of Downloads makes macOS ask the user. The prompt's text names only D3DMetal: `macos/Runner/Info.plist:32-33`, `en.lproj/InfoPlist.strings:5`, `es.lproj/InfoPlist.strings:5`.

**Tests:** `test/app/switch_page_test.dart`, `test/app/switch_bloc_test.dart`, `test/data/switch_repository_test.dart` (the fake Mac), `packages/engine/test/switch_test.dart`, `packages/engine/test/switch_links_test.dart` (the link guard), and the Switch page in `test/app/pages_test.dart`.

## On this Mac (2026-12-03: existence checks and names only)

- `/Applications/Ryujinx.app` is there: step 1 is done.
- `prod.keys` is in neither place Ryubing reads, and `bis/system/Contents/registered/` is empty: keys and firmware are missing.
- No `.keys` file under `~/Downloads` (three levels deep).
- The emulator came as `ryujinx-1.3.3-macos_universal.app.tar.gz` in Downloads: the user unpacks it and moves the app by hand.
- **So the user is stuck at the keys.** B helps only once the keys are somewhere Bodega looks, and no text may say how to get them.

## Lines that bound it (`.claude/CLAUDE.md`, "Lines not to cross")

- **Never downloaded or bundled:** the emulator, keys, firmware and games. The one link is the emulator's official page.
- **Reading:** Bodega lists a folder only to tell empty from not, or to find game files, native apps and `.keys` files **by name**. So B's search is allowed as it is.
- **Copying the keys:** "Only at the user's pick". B copies after one click on what Bodega found. **The rule and the switch-support spec (`platform-and-rules.md` SN7, its "Reading" row) must say that this click is the user's pick**, as the user's decision of 2026-12-03.
- **Guides:** of the keys and the firmware, text says only that they come from the user's own console and how Bodega puts them in place. Of the emulator, only that it is missing, that Bodega opens its page, and that its app goes in Applications.
- **Quarantine:** Bodega never strips an emulator's quarantine. So it does not unpack the `.tar.gz` or move the app itself: unpacking with `tar` would drop the quarantine that the Finder keeps.
- **nxnative:** Bodega never finds `prod.keys` for it. B is for the emulator only.
- Agents never start the emulator. The app's Switch code runs no tool and reads no file (SA20): the search lives in the engine, reached through the repository.

## Options

**A · finding the emulator by itself**
1. **Poll every 3 s** while the page shows and no install is found, as D3DMetal does. Cheap: with no `Info.plist`, `find` runs no tool.
2. Watch `/Applications` and `~/Applications` (`Directory.watch`, FSEvents). No polling, but more code and two watchers.
3. Only on return to the front (today).

Recommended: 1, plus the text no longer asks for "Check again".

**B · finding the keys by themselves**
- An engine function beside `findGptkDmg`, `findSwitchKeys(dir)`, gives the folders under Downloads that hold a `prod.keys`.
- The status carries what it found. The panel offers "Use the keys in Downloads" and the click adds `installKeys([folder])`, which copies that folder's `.keys` files, as the emulator's own "Install keys" takes a folder.
- It looks while the keys are missing, on each load and on each poll.
- The Downloads prompt's text grows to name the Switch keys, in both languages.

**D · the checklist**
- The panel shows four steps (emulator, keys, firmware, games), each done, current or to do.
- Only the current step shows its action and its line of help. Each step ticks itself from the status and from the list of games.
- When all four are done, it folds into one line, with the options (full screen, headless) below as today.
- Native games need none of the first three, so the list says so in one line and blocks nothing.

## Open questions (a default for each)

1. **How deep B looks:** Downloads and its direct subfolders (an unzipped `keys/` folder). Default: yes, two levels.
2. **Which files:** the folder that holds `prod.keys`, with its other `.keys` files, as Ryubing's "Install keys" takes. Default: yes.
3. **When B looks:** while the keys are missing, with or without the emulator, since `installSwitchKeys` works before it. Default: yes. The first look may show macOS's Downloads prompt once.
4. **Copy without a click?** No: the user chose one click.
5. **What A polls:** only while the emulator is missing, since with it found every check runs `plutil` and `xattr`. The firmware ticks when Bodega comes back to the front, as today. Default: yes.
6. **Where the checklist goes:** in the panel's place, at the right or below the games, as today. Default: yes.
7. **The `.tar.gz`:** the help line may say to open the file downloaded and put `Ryujinx.app` in Applications, which the text rule allows. Default: yes.
8. **Where the decision is written:** `.claude/CLAUDE.md` "Lines not to cross", and `.sdd/switch-support/specs/platform-and-rules.md` SN7. Default: both, in the same commit.
