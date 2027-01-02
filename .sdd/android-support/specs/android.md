# Spec: Android games

**AN1 Where.** The section shows on Apple silicon Macs with macOS 15 or later. On an older macOS it says which one it needs. Elsewhere it does not exist.

**AN2 Optional.** Bodega's package holds nothing of the engine or of Android.
- Before downloading, the section says what is downloaded and how much, and how much disk it needs; with less free, it does not start.
- The download shows progress, can be cancelled, and continues where it stopped.
- The engine is accepted only with Bodega's release signature, and the Android image only with the SHA-256 pinned in Bodega. A wrong file is deleted and nothing changes.

**AN3 Where it shows.** Android shows inside Bodega's own window, in its section (AN19), and in a window of its own only if the user moves it there. Each Android is in one place at a time. It opens on Bodega's home (AN15), and the whole Android, with its own home screen, settings and every app, is one click away.
- With Android stopped, it starts it and shows that it is starting.
- Opening an Android that is already open shows it where it is.
- Touch, wheel, keyboard and sound work in it. It resizes without distorting the picture.

**AN4 The bar.** Beside the screen, in groups: back, Android's home, recent apps; controls, rotate, shake; volume and mute; screenshot, its folder, install an APK, full screen; free memory and settings at the bottom. Each has a name for VoiceOver and a tooltip, in English and Spanish. The look is Bodega's; no code, image or brand of BlueStacks.

**AN5 Installing apps.** `.apk`, `.xapk`, `.apkm` and `.apks`, from the bar, from the section or dropped on either.
- A file that cannot be installed says why: damaged, 32-bit only, x86 only, no space.
- No text says where to get games.

**AN6 Controls.** Keys, mouse and controller can be put on a game's touch controls, and each game keeps its own.
- An editor over the game places, moves and removes: a button, a four-key stick, a swipe (each key press is one swipe, for games played by swiping; added 2026-12-30), a mouse look area and a controller button. It saves at once, and can be put back as it was.
- While playing, the keys can be shown over the game or hidden. A key that writes in a text field is not taken by the controls.
- A game with none yet starts with some (added 2026-12-30): its own where Bodega knows it, and otherwise a stick on WASD, swipes on the arrows and a tap on Space. What the user leaves there, even nothing, stays.
- A button may tap twice at each press.
- A key belongs to one control. While the mouse looks, its buttons may press controls; the look's key or Esc leaves it.
- With no control on the controller, the game gets the controller itself.
- A zoom (keys or the wheel pinch), an aimed skill (held, it follows the pointer; let go, it casts) and up to ten taps at each press (added 2026-12-30, the user's decision: what BlueStacks has).
- Macros (the user's decision of 2026-12-30, which changes "no macros"): the touches the user made are recorded and made again once, by a key or the menu. Saving one says that many online games ban them. None comes with Bodega, and nothing hides them from a game.
- Shift+Tab shows or hides the keys over the game, as in BlueStacks for the Mac; the menu says so.
- The bar's button opens a menu: edit, use or not, show the keys, their opacity, macros, import, export and back to the starting ones.
- No aim help.

**AN7 Games in Bodega.** The section lists each Android's installed apps, with icon and name, also with it stopped. Opening one starts that Android if needed and shows it in its window. In M6 they are also in the Library, which must work the same for whoever has no Android.

**AN8 Stopping.**
- Closing the window asks once whether to stop Android or leave it running, and remembers the answer.
- The section says whether it runs, and stops it.
- Quitting Bodega does not kill it halfway: its data is saved first.
- It never starts with the Mac.

**AN9 Removing.** "Remove engine" keeps the games and their data. "Remove everything" says how much space it frees and that games and saves are lost, and asks to confirm. Nothing of either remains after it.

**AN10 Honest with games.** Android says what it is; Bodega does not pass it off as a phone nor get round integrity checks or anti-cheat. The section warns that some online games and banking apps will not open.

**AN11 Closed.** Android's debug port answers only on this Mac. Android sees none of the Mac's files but one shared folder of its own. Camera, microphone and location are off until the user turns them on. Bodega sends no list of installed apps anywhere.

**AN12 Google Play.** Offered from the first version, while installing Android and later from the section (the user's decision of 2026-12-24).
- It is the user's choice, not ticked beforehand. The text says that it is a third party's package (MindTheGapps), not Google's nor Bodega's, and that signing in or some apps may fail.
- It is downloaded from that project's own releases, for the exact Android version, and checked against its published digest. Neither Bodega, its engine, its image nor its releases contain any Google app.
- Without it everything else works, with APK files. If it fails to install, Android goes back to how it was.
- Bodega never sees the Google account: the user signs in inside Android.
- The Android Emulator, its libraries and its images are not used.

**AN13 Speed.** On the user's Mac (M2 Pro, 16 GB): the light game chosen in M0 holds 60 fps, and the heavy one stays playable in the user's judgement. Android reaches its home screen within a minute, first start aside.

**AN14 Beside Avo.** With Avo installed, neither touches the other's data, agents or apps.

**AN15 The home.** The window's first tab, drawn by Bodega and not by Android.
- The installed games and apps with their icon and name, the last played first, and a search box.
- Buttons for Google Play, if installed, for installing an APK, and for the whole Android. With no games yet, it says how to add one, not where to get it.
- It shows the known games while Android starts; one clicked then opens as soon as it can.
- Right-clicking a game: open, controls, uninstall. Uninstalling asks first and says that its saves are lost.

**AN16 Tabs.** One tab per game open, beside the home's.
- Choosing a tab brings its game forward. Android pauses the others, as a phone does.
- Closing a tab closes its game. A game that closes by itself loses its tab.

**AN17 Settings.** For each Android: resolution, frame rate limit, memory and processor cores. What needs a restart says so and offers it. It offers only what fits the Mac.

**AN18 Several Androids.** The section lists them with name, state and disk used.
- Create, open, stop, rename, duplicate and delete. The one from before this change stays as the first, untouched.
- Each has its own apps, saves, Google account, controls and settings. Creating one downloads nothing again.
- Duplicating needs that Android stopped, and says that its games, saves and Google account are copied too.
- Deleting says the space it frees and that its games and saves are lost, and asks. Nothing else is touched.
- Up to two run at once, if their memory together leaves the Mac 4 GB. Otherwise the second does not start, and the message says to stop one or lower its memory.
- Quitting Bodega saves all of them first (AN8).

**AN19 Inside Bodega.** The Android section is the home (AN15), the tabs (AN16), the bar (AN4) and the picture; what installs, updates and removes the engine is behind its settings.
- The engine has then no window and no icon of its own in the Dock.
- Bodega's side bar can be hidden while playing, and comes back with one click. In full screen a game has the whole screen; the pointer at the top edge brings the tabs back.
- In full screen, here or in its own window, holding Esc leaves it, and says so on entering; a short press is still Android's back.
- Going to another section of Bodega pauses the game, and coming back shows it as it was.
- What is typed goes to the game only while its picture has the focus, and Bodega's own shortcuts work again on leaving it.
- It is as smooth and as quick to answer as the window apart, or this does not replace it.
- If Android fails, Bodega goes on, says so and offers to start it again.
