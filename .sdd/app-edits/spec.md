# Spec · app-edits

## Why

An app's title, picture and arguments are fixed when it is added. "Run with options" takes variables for one run, and "Save as a launcher" keeps them by the exe's file name, so every `setup.exe` of a bottle shares them.

## What

### Engine

- **AE1** An app's edit is its title, arguments, variables and picture, kept by the app's key in `edits` of `apps.json`. What equals the app's own is not kept, and an app without edits has no entry.
- **AE2** The edit is laid over the app; the app itself does not change. `gameFor` matches by title, so renaming an app must not lose its game's configuration.
- **AE3** `openApp` passes the edited arguments and the edit's variables. The order is: backend, game's fix, bottle, program, **the app's edit**, this launch.
- **AE4** A Steam game's arguments are `-applaunch <id>` and always stay: the edit's are added after them. Any other app's are replaced.
- **AE5** The picture is copied into the bottle's `icons/` under a new name each time, because Flutter caches by path, and the old copy is deleted. It is a PNG, JPEG, GIF, WebP, BMP or ICO, told by its first bytes, up to 16 MB, or a program's own icon. Anything else is `BadChoice`, and the app keeps the picture it had.
- **AE6** Removing an app from its bottle removes its edit and picture. Opening it with the Rosetta engine in a new bottle takes them along. Moving a bottle to the Native engine already copies `apps.json` and `icons/`.

### App

- **AE7** "Edit…" in the app's menu, in the library and in the bottle: picture, name, arguments and variables (`NAME=value`, one per line), and "Restore defaults".
- **AE8** A field left as it was is saved as it was, without going through its text form: arguments with quotes do not survive it.
- **AE9** A bad line of variables or a picture that cannot be used shows in the dialog, which stays open; nothing else is saved.
- **AE10** "Run with options" from an app starts with its variables.

## Compatibility

An older Bodega ignores `edits` and drops it when it writes `apps.json`.
