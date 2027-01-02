# Tasks: android-support

## M0 Spike (decides)

- [ ] **T1 (user) Speed.** Try Avo as published with one light and one heavy game: smoothness, sound, controls (AN13).
- [x] **T2 Build** the pinned Avo on this Mac, signed ad hoc, and start its Android with no window. Needs the user's go for the downloads, with their sizes.
- [x] **T3 One window.** The whole Android in a window, by design §3; measure its frame rate. A screenshot for the user.
- [x] **T4 The image.** The build server's terms, and whether a pinned build stays. Choose the source (design §5).
- [x] **T4b Google Play** in the spike: it installs, and the store opens to its sign-in page. Signing in is the user's (AN12).
- [x] **T5 Gate.** Results to the user, who decides whether to go on: they used the window and the Play Store, put T1 off and said to go on (2026-12-24).

### Results (2026-12-24, M2 Pro, 16 GB, macOS 27.0.1)

- **T2.** Avo `8758854` builds here: the renderer in 1 min 38 s, `avo-vmm` in 9 s. Signed ad hoc with the hypervisor entitlement, it runs alone, without Avo's daemon or anything installed. Android 17 (build 16644040, a 1.1 GB download, 3.7 GB on disk at first) reached its home screen in about 20 s, first start included.
- **T3.** Design §3's first way works: display 0's frames come through shared memory with the lock screen, the launcher, its navigation buttons and Settings; touches, home and back work. The user tried it in a small viewer.
- **Speed.** A test app of ours (GLES through ANGLE, Vulkan and Metal, 1600x900): 59 to 60 fps with up to 6000 draw calls a frame, and with a 200-step shader. Settings: 8 ms per frame in the median, 2% janky. This is not a real game, which T1 still is.
- **T4.** The build server keeps builds for long: the oldest of this branch is of March 2025. No terms page was found. The image's own notices put its bundled apps (Calendar, Camera, Contacts...) under the Android SDK license, among others, so **we do not host a copy**: each user's Bodega downloads it from Google's server. Google can still close that door; the way out is our own AOSP build without those apps.
- **Learned.** The guest needs Avo's fixes from its daemon: without them a missing UWB radio makes Android write a bug report at the first start. Keys above 248 (recent apps) do not go through the engine's keyboard.
- **T4b.** MindTheGapps 17.0.0 (2026-11-27, 544 MB, digest checked) installs: verity off, restart, `remount`, restart, copy, restart. The Play Store opens and asks to sign in, which the user did.
- **Install lessons.** `remount` must run with `umask 022`: with the console's 077 the overlays are closed to all but root and Android restarts for ever. The virtual Wi-Fi starts off and must be turned on and joined (`VirtWifi`). Bluetooth has no radio and must be off. The engine powers Android off when the process that started it ends. Files reach Android fast through its network from the Mac's 127.0.0.1 (10.0.2.2 inside), with no adb.
- The engine writes its shader cache in `~/Library/Caches/Avo`: ours must use its own folder (AN14).

## M1 Engine

- [x] **T6** `android/`: pin, patch, build script, notices (AN12, AN14).
- [x] **T7** The window and its bar (AN3, AN4), both languages.
- [x] **T8** The socket (design §2) and the real test of design §7, `android/test.py`.
- [x] **T9** Closing, stopping and saving (AN8); ports, folder and permissions (AN11).
- [ ] **T10 (user)** Try the window.

### Results (2026-12-24)

- The app is 34 MB. The image unpacks in 13 s; the first start takes 28 s, later ones 10 s.
- Our test app installs in 0.3 s and opens. A second start passes on what to open and ends. `quit` and SIGTERM close in about a second, with nothing left running; killing the app powers Android off and the next start is fine.
- Google Play installs through the app in 2 min 25 s from a package already on disk. The engine listens on no port.
- Seen in the window: the start, the home screen, and Settings in portrait. Not checked: sound by ear, dropping a file, the close question and full screen, which are T10.

## M2 Section

- [x] **T11** `android.dart` and its tests: AN1, AN2, AN9.
- [x] **T12** Repository, bloc, page, route and side bar; ARBs (AN1, AN2, AN5, AN8, AN10, AN12).
- [x] **T13** The workflow that builds and signs the engine.
- [ ] **T14 (user)** Install, open and remove from Bodega.

### Results (2026-12-24)

- Through `android.dart` with the real engine and image, in a temporary data folder: installed in 16 s from files on disk, our test app went in, "remove engine" left it, and after installing again it was still there (its first install time stayed). "Remove everything" left nothing.
- A damaged file is refused with its reason. 32-bit, x86 and too-new apps have their words, not tried with a real one.
- Cancelling keeps what was downloaded and the next try goes on from there, against a local server; Google's server answers ranges.
- The engine's own download needs the release `android-0.1.0`, which `release-android` publishes. That workflow has not run: GitHub starts it by hand only once it is on `main`.

## M3 Interface

Re-planned on 2026-12-28, at the user's request (proposal, "The user's decision").

- [x] **T15** Check in the real engine what the plan supposes: a task brought forward and stopped by command, names and icons of installed packages, touches with several fingers, two engines at once, another resolution, a frame rate limit. What fails goes back to the user.
- [x] **T16** The app list with icons, kept for when Android is stopped (AN7, AN15).
- [x] **T17** The home and the tabs (AN3, AN15, AN16).
- [x] **T18** The bar and the settings (AN4, AN17).
- [x] **T19 (user)** Tried on 2026-12-29: it must be inside Bodega's window. M3b.

### Results (2026-12-29)

- **T15.** All of it holds in the real engine: `am start` brings an open app forward without restarting it, a stopped app leaves the list of tasks, names, icons and "is a game" come from the engine, three fingers arrive as three, the frame limit applies at once up to 60 and with a restart above, and 1280x720 with 4 GB takes effect after a restart. Two Androids ran at once with 4 GB each. A copy of an Android's folder took no disk and no time, but its `images/selection.json` names the image by its whole path, which a copy must correct, and it keeps the same Android id.
- **T16 to T18.** The hidden window was driven against a test Android: open from stopped, change of tab, home, close, uninstall and restart. The tabs' rules have their own check, `android/Tests/check.swift`.
- In full screen, a game hides the tabs and the bar.
- Not seen: the picture in the new window, the mouse on tabs and bar, dropping a file on the home, the sheet of settings over the window and full screen, which are T19.
- With the Mac busy, tests of Mach9 with a short time limit failed in some runs of the engine's suite; they pass alone, and nothing here touches them.

## M3b Inside Bodega

- [x] **T19b Gate.** Android's screen in Bodega's window: frames drawn, mouse, keys and focus against the window apart (AN19).
- [x] **T19c** The engine tells its state, tabs and settings through the socket.
- [x] **T19d** Home, tabs, bar and settings in Flutter, both languages; side bar hidden, full screen.
- [x] **T19e** "Move to its own window" and back.
- [x] **T19f (user)** Play inside Bodega. 2026-12-30: Subway Surfers from Google Play works well; asked for a key to leave full screen, now Esc held.

### Results (2026-12-29)

- **T19b.** In a debug build of Bodega, a test game that redraws every frame was drawn as often as the engine gave it, about 60 per second. A touch fell on its point, keys went to the game after a click on it and to Bodega's own field after a click there, and a dialog over the picture takes the clicks.
- `desktop_drop` covers the page with a view that took the clicks meant for the picture: `MainFlutterWindow` takes it out of the hit test. That dropped files still arrive is part of T19f.
- **T19c to T19e.** A whole Bodega with a data folder of its own went from Android stopped to a game (9 to 13 s), to another section (the game's place is kept and Android goes home), back to the game, home and settings. The engine ended 3 to 4 s after Bodega did.
- The engine ends with Bodega unless its own window is open or the user once chose to keep Android running.
- Not seen: full screen, the move to its own window and back, a real game, sound.

## M4 Controls

- [x] **T20** Keys, mouse and controller to touches, one file per game (AN6).
- [x] **T21** The editor over the game (AN6).
- [x] **T21b** What BlueStacks has (the user, 2026-12-30): starting controls per game, the controls' menu (use, show, opacity, import, export, back to the starting ones), zoom, aimed skills, repeated taps, macros; shake, mute, screenshots' folder, install and free memory in the bar (AN4, AN6).
- [ ] **T22 (user)** Play with keys and with a controller.

### Results (2026-12-30)

- The rules (`Controls.swift`) have their check, `android/Tests/check_controls.swift`. The editor was driven with simulated clicks and keys against a simulated engine: add, choose a key, resize, drag, undo, saved file, and keys as text while Android's keyboard is up.
- In a real Android: two touches at once arrive (`pointerCount=2`), the engine takes the controller's state, and `mInputShown` tells a text field.
- `writing` is asked once a second: a key pressed in the first second of a text field may still go to a control.
- Not seen: a real game, a real controller, the mouse look with a real mouse.

## M5 Several Androids

- [ ] **T23** `android.dart` and the CLI with several homes: create, rename, duplicate, delete, the limit of memory (AN18).
- [ ] **T24** The list in Bodega's section, both languages (AN18).
- [ ] **T25 (user)** Two open at once.

## M6 Library

- [ ] **T26** The Library with entries that have no bottle (AN7).

## M7 Release

- [ ] **T27** CLAUDE.md, README with credits and version 1.25.0 done (2027-01-02); the website is left for the release.
- [ ] **T28** Pull request and release, after the user's go.
