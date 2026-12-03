# Design · switch-setup

Only the choices that are not obvious from the specs.

## 1 · Who owns the timer

The page owns it, the bloc decides.
- `SwitchPage` is already a `StatefulWidget` with an `AppLifecycleListener` (`switch_page.dart:36-56`). A `Timer.periodic` beside it lives exactly as long as the page shows, with no "start" and "stop" events.
- `SwitchBloc` is app-wide (`main.dart:67`). A timer inside it would keep polling on other pages, or need two more events to start and stop it. D3DMetal's bloc owns its timer (`backends_bloc.dart:150-153`) because its wait starts from a button, not from a page.
- `poll` checks what is missing on each tick (SS7). So the timer is dumb and cheap, and the rules live in one tested handler.

## 2 · What a poll costs

| Missing | What a poll runs | Processes |
|---|---|---|
| The emulator | `checkSwitch` (two folders stat'd, no `Info.plist`) and `findSwitchKeys` | none |
| The keys only | `findSwitchKeys`: at most Downloads and its direct subfolders listed | none |
| The firmware only | nothing | none |
| Nothing | nothing | none |

With the emulator found, `checkSwitch` would run `plutil` twice and `xattr` once (`switch.dart:1209-1232`), so the poll never calls it then. The firmware ticks when the user comes back from the emulator's window, as today.

## 3 · Why the folder, and why the newest

- Ryubing's own "Install keys" takes a folder and copies its `.keys` files (switch-support design, keys row). `installSwitchKeys` already does the same with a folder source. So B passes the folder that holds `prod.keys`, and `title.keys` beside it comes along, with no new copy code.
- A user who saved their keys twice has two folders. The newest `prod.keys` is the one they most likely mean, as `findGptkDmg` takes the newest dmg (`backends.dart:88-97`). The folder is shown before the click.
- Two levels (Downloads and its direct subfolders) covers a file saved there, and a zip the Finder unpacked into a folder. Deeper would list folders full of other things, for little gain.

## 4 · Why `prod.keys` decides

The emulator needs `prod.keys`; `title.keys` alone does not make the keys row green (`checkSwitch`, `switch.dart:368-372`). So the search looks for `prod.keys` by name, and the copy takes the folder's other `.keys` files with it.

## 5 · The checklist replaces the chips

- The three chips said the state, but not what to do first. The checklist says both, and shows one action at a time, as the panel already did with its buttons (`noKeys`, `noFirmware`).
- The panel keeps its place: 380 px at the right of the games from 760 px, below them otherwise (`switch_page.dart:24-25`).
- Games are step 4 because a set-up emulator with no games is still not "ready" for a user who just started. The empty state in the centre still offers "Add games" too: both buttons add games in the same way.

## 6 · What Bodega does not do, and why

- **Unpack the emulator's `.tar.gz`, or move `Ryujinx.app` into Applications.** The Finder keeps the quarantine attribute when it unpacks; `tar` run by Bodega would not, so Bodega would in effect strip the emulator's quarantine, which it never does (`.claude/CLAUDE.md`).
- **Copy the keys with no click.** The user chose one click, and the rule says the copy is the user's pick (SS3).
- **Look for the firmware.** Option C, which the user did not choose; the rule allows looking only for game files, native apps and `.keys` files by name.
