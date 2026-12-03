# EM: move a bottle to the other engine

## EM1: One move, both ways

`moveBottle(home, name, to:)` moves a bottle to the engine `to`. It works the way `moveToNative` works today:

- it creates the new bottle under a temporary name;
- it merges `drive_c` without `windows/`;
- it copies `apps.json` and `icons/`, and carries the settings;
- it deletes the old bottle, then renames the new one;
- a failure leaves the old bottle as it was;
- it refuses a running bottle (`BottleOpen`), and a move to the engine the bottle already has.

`moveToNative` calls it with `to: mach9`.

- *Scenario:* every existing PE12 test still passes unchanged.
- *Scenario:* a Native bottle moved with `to: bodega` → its kernel32 is x86_64 and its `drive_c` user files are there, while `windows/` is the new one's.
- *Scenario:* a failure during the copy → the old bottle is intact and no temporary bottle is left.

## EM2: Settings that fit the new engine

**Carried both ways:**
- user name, Windows version, `env`, `gpu`, `gamemode`, `configOff`, `optIn`, `verdicts`, `retina`;
- per-program `env` and `hud`;
- **per-app `native` options**. This is the fix: today's move drops them.

**Backends** (bottle-level and per-program) are kept only when the new engine knows the name; going to Rosetta, the layer must also be installed. Otherwise they become `auto`, or no exception.

**Moving to Rosetta,** a bottle whose apps include a catalog app with a bottle-level `sync` gets it (Steam → `none`).

- *Scenario:* `native` options survive Rosetta → Native → Rosetta.
- *Scenario:* `mtld3d` → `auto` on Rosetta; `dxmt` stays on both when installed.
- *Scenario:* a Native bottle with Steam in `apps.json` → `sync: none` after the move.

## EM3: The app offers it

A Native bottle's page shows **Move to the Rosetta engine…**, mirroring **Move to the Native engine…**: the same steps, progress and errors.

**Its confirm:**
- names the bottle;
- says the registry and installed runtimes don't move;
- names the apps that need the Native engine (ARM64) and won't run after the move.

After the move, the runtimes to reinstall show, as today.

- *Scenario:* bloc tests for `moveTo(bodega)`: steps, then success with the runtimes; failure → the error.
- *Scenario:* a widget test → the button on a Native bottle only, and the ARM64 app named in the confirm.
- *Scenario:* `pages_test` renders the bottle page with the new button, en/es, at all widths.

## EM4: CLI

`bodega rosetta-move <bottle>` moves a Native bottle to Rosetta and prints the runtimes to reinstall.

## EM5: A real check

In a temporary `BODEGA_HOME`, headless:
1. create a Mach9 bottle;
2. drop a file in `drive_c/users`;
3. `rosetta-move` it;
4. `bodega` shows it as Rosetta, the file is there, and a headless `wineboot` exits 0.

Nothing touches the user's bottles.

## EM6: Documented

The README's engine section says a bottle can move either way, and what doesn't move.
