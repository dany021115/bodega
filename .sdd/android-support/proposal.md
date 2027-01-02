# Proposal: android-support

## Why

Bodega plays Windows and Switch games. The user wants Android ones too, without leaving Bodega, and with the whole Android at hand, as BlueStacks gives it. Apple silicon runs ARM64 Android without translating the CPU, and Avo (Apache-2.0) has already solved most of the engine.

## What

1. **Bodega Android**, a separate Mac app built from a pinned Avo with our patches: one window with the whole Android and a side bar. It is not in Bodega's package.
2. **An Android section in Bodega** (Mac): install the engine, open Android, install APKs, list and open its games, remove it all.
3. **An interface of Bodega's over Android** (added 2026-12-28): a home with the user's games, a tab per open game, a fuller bar, controls per game and settings.
4. **Several Androids** (added 2026-12-28): create, open, rename, duplicate and delete them, with up to two open at once.
5. **Its games in the Library**, last.

## Order

Each milestone ends in something the user can try. **M0 decides:** if games do not run well, or the whole Android does not fit in a window, the change stops there.

| | Result |
|---|---|
| M0 Spike | Whether it is worth it: Avo's speed on the user's Mac, and Android's own screen in one window |
| M1 Engine | `Bodega Android.app`, built by a script |
| M2 Section | Install, open and remove from Bodega |
| M3 Interface | The home with the games, the tabs, the bar and the settings |
| M3b Inside Bodega | Android's screen, tabs, bar and settings in Bodega's own window |
| M4 Controls | Keys, mouse and controller on each game's touch controls |
| M5 Several Androids | The list of Androids, two open at once |
| M6 Library | Android games beside the others |
| M7 Release | 1.25.0 |

## Not in this change

Linux and Windows. Playing the same input in several Androids at once, macros, or anything automatic. Root. Phone profiles, or anything that hides the virtual machine. Android games in a LAN room.

## Impact

- New: `android/` (recipe and patches, as `wine/` is), a workflow, `packages/engine/lib/android.dart`, and a repository, bloc and page in the app.
- Changed: `HostCapabilities`, router, side bar, and in M6 the Library. `.claude/CLAUDE.md` gets Android's lines, and the README its credits and notices.
- Bodega without the engine: one more section and nothing else.

## Risks

| Risk | Answer |
|---|---|
| Avo is young and nearly one person's | Pinned commit, small patches; we must be able to maintain it |
| Google's build server drops the pinned Android, or its terms do not allow this use | Decided in M0: host the open-source image ourselves, with its notices and sources, if needed |
| 16 GB Macs: Android and a Windows game at once | Android gets a fixed share of memory, and Bodega says when it is running |
| Two Androids on a 16 GB Mac | Each has its share of memory; the second does not start if both do not fit, and it says so (AN18) |
| Google Play stops working, or its package disappears | It is an addition: Android and APK files work without it |
| Some games refuse to run | Said in the section. Never worked around |

## The user's decision

**Google Play from the first version** (2026-12-24), against the proposal's APK files only: many games need Google's services. Google does not license its apps for this, so Bodega ships none and the user chooses to add a third party's package, as in Avo (AN12). The risk that remains is Bodega offering that download; the package's project could also disappear.

**An interface over Android, and several Androids** (2026-12-28), against the proposal's bare Android and only one of them: after trying M2, the user found plain Android too basic. The comfort of BlueStacks, with Bodega's own design (AN4).

**Inside Bodega's window** (2026-12-29), against design §1's window apart: the user asked from the start not to leave Bodega. The window apart stays as an option, "Move to its own window", and is how two Androids are seen at once.
