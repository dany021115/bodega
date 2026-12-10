# Screens

As before: blocs with `bloc_test` and fake repositories; every screen in `pages_test.dart` at 720, 801, 1100 and 1921 px; you accept the visuals. You test the operations that have a window.

## Milestone 1

### V1 · Sidebar
From top to bottom: `Biblioteca` ("Library"), `Instalar` ("Install") (`/catalog`), the `Botellas` ("Bottles") title with its list, and at the bottom `Backends` and the theme.

- Each bottle: name, a dot if it is open, and a warning if it is incomplete.
- The bottle of the current route is highlighted.
- With many bottles, only their list scrolls.
- Below `DESKTOP`: icons only, with each bottle's initial and a tooltip.

**Scenarios (widget test `SideBar`):** at 1000 px the names show; at 600 px, initials; it highlights the current bottle, and the dot if it is open; 50 bottles don't overflow.

### V2 · Routes
`/bottles/:name` is the bottle screen. `/bottles` goes to `/library`, and so does deleting a bottle. A bottle that doesn't exist shows a notice with a way back to Library.

**Scenario (test `router`):** those redirects, and the `/setup` ones stay the same.

### V3 · Bottle screen
A header with the name and the status (`Abierta` ("Open"), `Cerrada` ("Closed") or `Incompleta` ("Incomplete")); a center with its applications; a 270 px right column with collapsible sections that remember whether they were expanded.

- If the content is narrower than 760 px, the column moves below the applications.
- In this milestone, the column holds what already exists: Run a program, Stop and Delete; Graphics, msync and exceptions; and Logs.
- Logs open in a dialog, with their last 2,000 lines.

**Scenarios (`BottleDetailBloc` and `pages_test`):** loads applications and settings; an empty bottle invites you to install; switches to a single column below 760 px.

### V4 · Applications of a bottle
A grid of icons with titles. Double click or Enter opens. Right click or the `⋯` button: `Abrir` ("Open") and `Ocultar` ("Hide").

The icon is the program's real one; if there is none, the catalog logo; if not, the initial. A broken image falls back to the next one.

**Scenarios (widget `AppTile` and `AppIcon`):** double click opens; a single click doesn't; Enter opens; `⋯` offers both; the icon's three fallbacks.

### V5 · Library
The applications of all bottles, with icon, title, bottle name, bottle status, `Abrir` and, if the bottle is open, `Parar botella` ("Stop bottle"). When empty, it invites you to `Instalar`.

**Scenarios (test `LibraryBloc`):** lists those of several bottles, including the detected ones; a bottle without applications doesn't show up.

### V6 · Opening several
`LibraryEvent.open` carries the bottle and the key.

- With the bottle open, another of its applications can be opened.
- The same application is not launched twice within 2 s: launching takes milliseconds, and a double click on `Abrir` would get through if we only checked while it is launching.
- `Abierta` is still per bottle, with everything from P7 and P8 of `flutter-app`.

**Scenarios (test `LibraryBloc`):** two applications in one bottle; a double click launches once; it stays open until it empties; closed when everything ends.

### V7 · What already exists, adapted
- **Catalog detail:** `Abrir` uses the bottle and the application.
- **Add another application:** chooses a new bottle or any ready one.
- **Bottles:** the sidebar list reloads on install, add and delete.
- **Window:** 1150×800 by default; the minimum stays at 720×480.

**Scenarios (tests `CatalogRepository`, `AddAppBloc`):** with two applications in `steam`, the catalog still marks Steam as installed; adding to a bottle that already has an application works.

## Milestone 2

### V8 · Actions
`Ejecutar con opciones…` ("Run with options…"), `Instalar en esta botella` ("Install in this bottle"), `Abrir unidad C:` ("Open drive C:") (in Finder), `Abrir terminal` ("Open terminal"), `Parar` ("Stop") and `Borrar botella` ("Delete bottle").

**Scenario (widget):** `Parar` only with the bottle open. Delete asks for confirmation, naming the bottle.

### V9 · Advanced settings
Graphics, Windows version, msync, high resolution, DLSS and AVX.

- msync and high resolution warn that they close the bottle.
- DLSS says that it needs a compatible game and that it hasn't been tested.

**Scenarios (test `BottleDetailBloc`):** each setting calls the repository and reloads; cancelling the warning changes nothing; an error is shown.

### V10 · Control panels
Wine configuration, Registry editor, Task manager, Control panel, Game controllers (`control joy.cpl`) and Uninstall programs.

**Scenario (widget):** each one launches its program with `LibraryEvent.run`.

### V11 · Run with options
A dialog with program, arguments, environment variables, the backend for that launch, Metal HUD, no AVX, and `Guardar como lanzador` ("Save as launcher") with its title. Also available from each application's `⋯`, already filled in.

Variables are written one per line as `NOMBRE=valor` ("NAME=value"). An invalid line is flagged and nothing is launched. `WINEDEBUG` is set here: there is no separate screen for log channels.

**Scenarios (test `RunOptionsBloc`):** launches with what was typed; saving creates the application; an invalid variable doesn't launch; a path that Wine doesn't accept gets a warning.

### V12 · Install with options
On the catalog detail: `Botella nueva` ("New bottle") by default, or a list; and `Instalador` ("Installer"): download by default, or choose a local file.

With an existing bottle, it warns if the entry asks for a different sync. Coming from `Instalar en esta botella`, the bottle arrives already selected.

**Scenarios (test `InstallBloc`):** into an existing bottle, it doesn't download if there is a local file; it rejects an existing bottle that isn't ready; the rest of P4 still holds.

## Milestone 3

### V13 · New bottle and import
At the foot of the bottle list: `+` with `Nueva botella…` ("New bottle…") (name and Windows version, with the name validated while typing) and under it `Importar botella…` ("Import bottle…"). Import asks for the file with the system's dialog (a `.gz`); like a copy, it belongs to `BottlesBloc`, so it goes on if the user changes page: the button says it is working and waits while any copy, export or import runs, and when it ends a message gives the new bottle's name, or says that the file is not a bottle Bodega can import safely. The app does not go to the new bottle, and the sidebar and the library are read again.

**Scenarios (test `NewBottleBloc`):** creates it and navigates to it; an invalid or repeated name, nothing is created. **(test `BottlesBloc`, `SideBar`, `ShellBody`):** an import shows it is running and then the bottle in the list; a file that is not a bottle is told and the list stays; one job at a time; the button asks for the file, does nothing if the dialog is cancelled, and waits while a job runs.

### V14 · Duplicate, rename and export
In Actions. All three warn that they close the bottle, and show that they are working without blocking the interface. Export asks where to save. On rename, the app goes to the new route.

**Duplicate:** a button in the Manage group, beside Delete. It asks the name of the copy, starting with the first free `<name>-copy`, `<name>-copy2`, …, cut so that it fits the 64 letters of R8; a name that is taken is flagged and cannot be saved. If the bottle looks open it then asks to close it, with the text every other change that stops a bottle uses, and only then lets the engine close it; a bottle that was started since is refused with the open-bottle error. The copy belongs to `BottlesBloc`, which outlives the pages: while it runs the button says so and no other copy starts, and when it ends a message says it, or why not, on whatever page the user is on, and the sidebar and the library are read again. The app does not go to the copy.

**Scenarios (test `BottlesBloc`, `BottleColumn`, `ShellBody`):** the bloc shows the copy running and then the new bottle in the list; a failure is told and the list stays; a second copy is ignored while one runs; the button asks first for an open bottle and passes `stop` only then; the message shows from the shell. 
**Export:** a button in the Manage group, between Duplicate and Delete. It asks where to save first, with the system's dialog, suggesting `<name>.tar.gz` (a name without `.gz` gets `.tar.gz`); if the bottle looks open it then asks to close it, with the same text as Duplicate, and only then lets the engine close it. It belongs to `BottlesBloc` too: while it runs the button says so, the bottle is left alone and no other job starts; when it ends a message names the file, or says why not.

**Scenarios (test `BottleColumn`, `BottlesBloc`):** it asks where, then exports; cancelling does nothing; an open bottle asks first and passes `stop` only then; it shows it is working and is blocked by any other job. The rest of V14 (rename) is as before.

### V15 · Storage in Settings
The Settings page already holds the app's own settings, so there is no separate Preferences entry. A `Storage` group under `General`:

- **Data folder:** its path, and `Open`, which shows it in the file manager.
- **Download cache:** its size, and `Empty`, which asks for confirmation. It is off with nothing to empty, and while something that downloads is running (an app install, a backend or engine install, a bottle's runtimes).

Changing the data folder is V16.

**Scenarios (test `StorageBloc`, `StorageSettings`):** the folder and the size; emptying leaves it at zero; an error is shown and the size stays; `Empty` is off while a download runs, and nothing is deleted without the confirmation.

### V16 · Change the data folder
On the data folder row, `Change…` picks a folder and asks for confirmation, saying that nothing is moved: bottles and engines stay where they are and the new folder starts with its own. The row then says to quit and reopen Bodega. `Use default` goes back, and shows only with a choice saved. Both are off while something installs.

At start, a chosen folder that is not there leads to the setup screen, which says which one, with `Check again` and `Use the default folder`.

**Scenarios (test `StorageBloc`, `StorageSettings`, `SetupBloc`, `SetupPage`):** nothing is saved without the confirmation; a refused folder shows why; the setup screen offers the default folder instead of asking for the runtime files.
