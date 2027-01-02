# Exploration: android-support

Phase: explore, 2026-12-24. No code changed. `engine/` is `packages/engine/lib/`, `lib/` is `apps/bodega/lib/`. Avo was read at commit `8758854` (2026-12-12): its documents and `avoctl`, not all of its code. Nothing was installed or run.

## 1. Problem

The user wants Android games in Bodega, beside the Windows and Switch ones:

1. A **whole Android in a window**, as BlueStacks gives it: its home screen, its settings, any app the user installs, with a side bar (back, home, full screen, rotate, volume, screenshot, install an APK, controls).
2. An **optional download**: Bodega's own package does not grow.
3. Its games also in Bodega's Library.

First on Apple silicon Macs, whose CPU runs ARM64 Android without translation. Out of this change: Bodega as a phone app, Windows (Bodega there is only the rooms) and Linux (§6).

## 2. The engines

| Engine | License | Verdict |
|---|---|---|
| **Avo** (`nizwar/avo`) | Apache-2.0; its engine crates BSD-3-Clause. Both can go into a GPL-3.0-or-later program, with their notices | **The base to use** (§3) |
| Google's Android Emulator and system images | The [SDK terms](https://developer.android.com/studio/terms) | **Out.** 3.1 grants use "solely to develop applications", and 3.4 forbids other purposes and redistribution. Open-source parts follow their own licenses (3.5), but the images with Google Play do not come under one that allows this |
| Kiln (`NKS1608/kiln-android-emulator`) | Launcher, player and `kilnctl` proprietary; only QEMU and the kernel modules are open | **Out** as a base. Its window is close to what the user describes, and it bundles LineageOS built from source |
| BlueStacks Air | Proprietary | Out. Never copy its code, look or brand |
| Our own, from AOSP and QEMU or crosvm | Open | Out: it redoes what Avo has already solved |

## 3. Avo

- **What it is.** A Mac app, version 1.1.2, macOS 15 or later, a 27 MB dmg signed with a Developer ID and notarized. `avo-vmm` (Rust, on Hypervisor.framework) boots an unmodified AOSP Cuttlefish image; graphics go through gfxstream and MoltenVK to Metal (GLES 3.2, Vulkan 1.3).
- **What it solves already.** Sound, network, controllers, key mapping with mouse-look, APK, XAPK, APKM and APKS installs, frame rates up to 120, a shader cache, shared folder. Many are hard-won fixes inside the guest, applied by its Swift daemon at each start, not by `avo-vmm`: taking `avo-vmm` alone would lose them.
- **What it lacks for us.** It shows each Android app in its own Mac window. Android's own screen (display 0) exists, but "no window shows" it (`docs/architecture.md`). So the BlueStacks-like window is **new work**. The pieces are there: the engine publishes each display's frames in shared memory and takes touches and keys on a control socket (`docs/engine.md`).
- **Driving it.** `avoctl` starts and stops Android, lists, installs and removes apps, and changes settings. It has no command to open an app: that is done by the Mac apps Avo makes for each one.
- **The Android image** is not in the package: it is downloaded from Google's public AOSP build server, checked against the server's MD5, with the API key that AOSP's own `cvd` tool ships. Avo asks for 10 GB of free disk.
- **Limits it states.** No 32-bit-only or x86-only apps. Most banking apps and some with DRM do not run. Some online games refuse a virtual machine; Avo identifies itself and does not hide.
- **Risk.** Created 2026-10-17, and nearly all of it by one person (542 commits; the next has 7). An open issue reports no sound on Android 17 (#31). Bodega would pin a version, and be able to maintain it.

## 4. How it would fit

| | A. Avo as it is | B. Bodega's own engine, forked from Avo | C. Its engine inside Bodega's Flutter window |
|---|---|---|---|
| What the user sees | One Mac window per app, Avo's brand | A whole Android in one window, with Bodega's bar | The same, inside Bodega's own window |
| Work | Small | Large | Largest: a texture plugin, input, and the daemon's guest fixes again |
| Fits the request | No: no Android desktop | **Yes** | Yes, but a fault in it can take Bodega down, and it is no optional download |

**Recommended: B**, as a separate app that Bodega downloads on demand, starts and stops. Its window is its own process, as a Windows game's is. Nothing of it is in Bodega.app.

- It needs `com.apple.security.hypervisor`. Bodega is signed ad hoc (`tool/package_macos.sh:159-161`), and so would be this app. To check: that the entitlement, the background agent (`SMAppService`) and the XPC identity checks work signed ad hoc; Avo's releases use a Developer ID and have stricter checks tied to it.
- The fork needs another name and bundle ids: Avo's brand is not ours.

## 5. Bodega's code

| Concern | Where | For Android |
|---|---|---|
| A family beside Wine's | `engine/switch.dart`, `lib/domain/repository/switch_repository.dart`, `lib/app/{bloc,presentation}/switch/` | The model: its own engine file, repository, bloc and page. No bottle |
| Shown only where it works | `switchGames` in `engine/platform.dart:69`, `platform_mac.dart:178` | An `androidGames` capability: Apple silicon and macOS 15 |
| Route and side bar | `lib/app/router.dart:115`, `lib/app/shared/widgets/side_bar.dart:149` | A new section |
| Optional engine: download, digest, progress | `installMach9`, `engine/mach9.dart:277` | The same steps, against Bodega's own release and its signing key |
| Library | `LibraryApp` requires a bottle (`lib/domain/entities/library_app.dart:9`) | Switch games have a page of their own for this reason. Putting Android games in the Library needs a change here |

## 6. Rules to decide

- **Google Play.** Google's apps are not free to redistribute. Avo offers MindTheGapps, a third-party package, at the user's request. Bodega would ship none. Whether it offers that download is the user's decision; without it, games come as APK files and those that need Google's services do not work.
- **Games.** As with Switch: Bodega does not host, link or explain where to get APKs of paid games.
- **Anti-cheat and integrity checks.** Never hide the virtual machine or pass off as a phone to get round them. Avo's phone profiles, which change the model apps see, stay out of the first version.
- **Linux.** Waydroid is the likely way and a different one: its own exploration, later.

## 7. Open questions

1. Do the games the user cares about run well on their Mac (M2 Pro, 16 GB, 49 GB free)? **It decides whether to go on**, and Avo as published answers it without any code of ours.
2. Can a window show display 0 at full speed, and does the guest's home screen work there?
3. Does the fork run signed ad hoc (§4)?
4. Under what terms does Google's build server allow an app to fetch images for its users? No terms page was found. If they do not, Bodega would build and host its own AOSP image, whose licenses allow it.
5. Google Play (§6). *Decided 2026-12-24: offered from the first version, as a third party's download the user chooses.*

## 8. Next

*2026-12-24:* the user has no time to try Avo now and asked to go on. That check is no longer a gate before `propose`: it is the first task of `apply`, and nothing of Bodega's is built before it passes.

Read in Avo's code since:

- **Question 3, nearly answered.** Avo's local builds are signed ad hoc: `engine/hvf/run-signed.sh` signs `avo-vmm` so with the hypervisor entitlement, `CallerPolicy` has a case for them, and its agent is a plain LaunchAgent for every build because `SMAppService` breaks ad hoc ones when they are updated (`host/Avo/DaemonAgent.swift`). An ad hoc build may load the Android SDK's renderer as a fallback (`GPURenderer.swift`): ours must not.
- **New risk: images vanish.** Avo's guest parts are made for exact Android builds, and stand aside on any other. It asks for its tested build "while the branch still has it". Bodega needs a build that stays available.
- **Size.** About 3 MB of Swift and 1 MB of Rust: a base to patch, not to copy into the repo.
- This Mac has what the build asks for: Xcode 27.3, XcodeGen, CMake, Ninja and Cargo.
