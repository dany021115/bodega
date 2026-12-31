# DXMT with Revit

A local change to DXMT (Highball's fork, commit `331c552`, LGPL-2.1 or later) for the bottle that runs Revit. The app and its
releases don't use it. **Don't send it to DXMT:** it doesn't meet the rules of that project's `AGENTS.md`.

## What was wrong

macOS has 65,535 Metal shared events for the whole computer. DXMT left some behind that no program held any more, and they
stay until a restart. After a day of Revit there were 65,534, only 8 of them in use, and every program that uses Metal
failed. There were two causes:

| Cause | Measured with DXMT as published | With the patch |
|---|---|---|
| A shared texture's port was registered in launchd, which keeps it after the program ends | 44 names and 21 events after one run of `shtex` | 0 and 0 |
| macOS 27.3 leaves an event for each new drawable presented without display sync | 44 after 20 resizes (`winswap resize 20`); 1 or 2 for each change of view in Revit | 0 |

In Revit 2027.4, on 2026-12-30: 12 changes of sheet, 7 model views and 7 window sizes left none, and after closing the
three counts were those of before opening it.

## What it costs

Display sync is always on, so frames never go above the screen's refresh rate. That is nothing to Revit but something to a
game, which is why this isn't for every bottle. `DXMT_DISPLAY_SYNC=0` turns that half off. `bodega-cli` doesn't pass
variables of the Mac on to programs.

## Build and put in place

Apply the patch to a checkout of `331c552`, then run `build-winemetal.sh SOURCE OUT` (its first lines say what it needs).
Only `winemetal.so` changes: with the bottle stopped, keep a copy of `backends/dxmt/wine/x86_64-unix/winemetal.so` in the
data folder and replace it. A reinstall of DXMT puts the published one back.

## Check

Build `tests/shtex.cpp` and `tests/winswap.cpp` with mingw-w64 and run them in a bottle with DXMT: `shtex.exe 200` must end
with `0 failed`; run `winswap.exe` with `present 20`, `resize 20`, `child8 6` and `hide 20`. Before and after each,
`ioclasscount IOSurfaceSharedEvent IOSurfaceSharedEventReference` must give the same difference between its two numbers, and
`launchctl print gui/$(id -u) | grep -c DXMT_shared` the same count.

## Not fixed

A program that creates and destroys Direct3D devices very quickly (1000 in a row) can hang on closing one, with the published
DXMT too. `dxmt_tasks.hpp` sets `destroyed` and notifies without holding `worker_mutex_`, so a worker can miss it. It is in
`d3d11.dll`, which needs the Metal compiler to build. Revit hasn't shown it.
