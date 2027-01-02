# Design: android-support

## 1. Parts

```
Bodega.app ── its socket ──> Bodega Android.app ──────────> avo-vmm (Hypervisor.framework)
 section, download, Library    our window and bar,            AOSP Cuttlefish, gfxstream -> Metal
                               Avo's core as a library
```

A separate process, so that a fault in it does not take Bodega down, and so that it can be optional.

**Changed on 2026-12-29:** the picture is in Bodega's window (AN19), and the process stays apart. `Bodega Android.app` runs with no window (`--background`). `avo-vmm` already publishes its frames in shared memory and takes touches and keys through a socket, so Bodega's Mac runner shows them itself, in a native view (`AppKitView`) with a Metal layer of its own: it does not go through Flutter's drawing. `Engine.swift` and `Screen.swift` of `android/` are compiled into both apps, from the one copy. The home, tabs, bar and settings are Flutter's; the rules of the tabs stay in the engine's process, which tells them through its socket. SwiftUI's stay only in the window apart.

## 2. `android/`: a recipe, not a copy

As with `wine/`: `build.sh` takes Avo at the commit in `inputs.json`, applies `patches/`, and builds. About 4 MB of others' code stays out of the repo, and moving to a newer Avo is moving the pin.

**Changed on 2026-12-24.** The first design patched Avo's whole app. Its core (`AvoKit`) can be used as a library, with folders of our choice, so ours is a small app of one process that links it. No agent, no Sparkle, no app per Android app, no `avoctl`, and nothing of Avo's look. One patch is left: display 0 takes the size we set, and the renderer comes only from our app, never from an Android SDK (AN12).

The app's folder is `--home <folder>` (AN14). Only its sockets are elsewhere, in the user's temporary folder, because their paths must be short. General fixes are offered to Avo.

Bodega talks to it through a socket that only the user can reach, named in `<home>/state.json`: a JSON line asked, JSON lines back, the last with `done` or `error`. Commands: `status`, `start`, `open [package]`, `install path`, `uninstall package`, `google-status`, `google-install [path]`, `google-remove`, `screenshot`, `stop`, `quit`. A second start on the same folder passes its `--open` to the first and ends. `--headless` has no window, for tests; `--import <zip>` unpacks the image Bodega downloaded.

## 3. The window

It shows Android's own screen (display 0, 1600x900): the engine publishes its frames in shared memory and takes touches and keys. Android turns its picture inside that size, so the window turns it back for portrait apps. 

**The interface (M3).** Drawn by `Bodega Android.app` in SwiftUI, with Bodega's colours, not inside Android: nothing is added to the image, and it is there while Android starts.

- **Home.** Names and icons come from the engine's own list. `<home>/apps.json` repeats what Bodega's section and the Library need of it, for when Android is stopped. The last played dates and the resolution are in `<home>/window.json`.
- **Tabs.** Android shows one app at a time on display 0, so a tab is an Android task: choosing it brings the task forward, closing it stops the app. No second display, so no more memory or graphics work.
- **Controls (M4).** Ours, over the engine's touches, which take several fingers. One JSON file per package in `<home>/controls/`, with places as fractions of the picture, so that they last through a change of resolution. Controllers come through Apple's GameController.
- **Settings.** `VMConfig` for memory and cores. The resolution is fixed when Android starts, so it needs a restart.

## 4. Bodega's side

- `packages/engine/lib/android.dart`: status, install, open, stop, remove, Google Play, over the socket of §2; `bodega android …` in the CLI. It pins the engine's version and the image's build, size and SHA-256.
- **Engine download.** The release `android-<version>` of Bodega's repository, checked against `SHA256SUMS-android`, which the release key signs (`data/service/signed_sums.dart`, as Bodega's own updates). A new engine comes with a new Bodega, which pins it. The CLI does not download it.
- **Image download.** `BodegaAndroid --image-url` asks Google's build server for a short-lived link; the app downloads it, keeps the part when cancelled, checks it and hands it to `--import`.
- **An app installed with Android stopped** starts the engine without its window (`--background`).
- **Remove engine** deletes the engine and the image. Android's disk stays, with its working copy of the system, where Google Play is.
- `HostCapabilities.androidGames`. `domain/repository/android_repository.dart` with its implementation, bloc and page. Layers as always: only `data/` knows the engine.
- State lives in `$BODEGA_HOME/android/`: `engine/`, `home/` (the first Android: its image and data), `homes/<id>/` (the others) and `downloads/`.
- **Several Androids (M5).** One process of `Bodega Android.app` per folder: `--home` already separates sockets, state and data. The name is in `<home>/name`. A new one takes the image, and a duplicate takes the whole folder, as APFS clones: they are made at once and take new space only as they change. Bodega counts the open ones and their memory before starting another.
- **Library (M6).** `LibraryApp` requires a bottle. The Library's list gets a second kind of entry; no false bottle, which would reach Wine.

## 5. The Android image

Pinned by build and SHA-256, because the guest fixes match exact builds. Each Mac downloads it from Google's public build server. Not hosted by us: part of it is under the Android SDK license (M0's results). If that server stops serving it, the way out is our own AOSP build without those apps.

## 6. Signing

Ad hoc, as Bodega: `avo-vmm` with the hypervisor entitlement, and nothing that starts with the Mac (AN8). What Bodega downloads is checked against its signed `SHA256SUMS`. Quarantine is removed only from it, which is ours.

Google Play makes `/product` writable through an overlay and changes how the graphics layers load (Avo's `docs/engine.md`, "Vulkan driver wrapper"): both cases, with and without it, are tested.

## 7. Tests

- Engine: download, resume, wrong hash, no space, removal, with a fake server and a fake engine.
- App: bloc and page, both languages, 1.0 and 2.0 text.
- Real: a script starts the built engine with no window, installs a test APK of ours, opens it, takes a screenshot and stops it. Agents run only that; games are the user's.
