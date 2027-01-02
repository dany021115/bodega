# Patches on Avo

Applied in order by `../build.sh` on the commit in `../inputs.json`.

| Patch | What it does |
|---|---|
| `0001-library-use.patch` | Android's own screen takes the size the app sets (Avo never shows it and makes it a phone's), and the renderer comes only from the app: never from the Android SDK nor a folder named in the defaults. |
