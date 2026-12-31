# Autodesk Revit 2027 in Bodega

**It runs, on one Mac.** On 2026-12-30 and 31 Revit 2027.4 (trial) ran on an M6 with macOS 27.3, first on Bodega's
published engine of 2026-12-18 with the changed libraries swapped in one by one, then on a complete engine built from the
whole series. That local build lacks the parts that need other libraries of the Mac: the Unix half of `bcrypt`, `crypt32`,
`secur32`, `winebus`, `winegstreamer` and `winspool`, and the loader, stayed those of the published engine;
none of the new patches changes them.

What ran: Autodesk's sample project with its cover sheet, a floor plan and a 3D view, a new project with walls, saving it as
a new file and opening it again in a new session, and a small house with seven sheets, exported to PDF. On the complete
engine: the checks of `wine/tests/revit`, opening that house, drawing a wall, editing a text at extreme zooms, saving, opening
it again, the PDF, and 25 minutes of changing views, adding and deleting walls and saving, 468 rounds without a failure.
Nobody has repeated it on another Mac, nobody has worked in it for a whole day, and the `build-engine` workflow has not
built this series yet.

Nothing here touches Autodesk's installer, licence checks or sign-in. The engine patches add Windows behaviour that Wine
lacks; Autodesk's own programs then decide. Each person needs their own Autodesk account and licence or trial, downloads
Revit from Autodesk and accepts its terms themselves. Autodesk does not support Revit on Wine, and Revit LT was reported
not to work.

## What it needs

| Need | Where it comes from |
|---|---|
| App package signatures, registry hives, services in session 0, `.config` folders, RichEdit's object model and more | engine patches `0032` to `0072` |
| .NET Framework 4.8 | Bodega, `deps install <bottle> dotnet48 all` |
| WebView2, for sign-in and the Home page | Bodega, `deps install <bottle> webview2 x64` |
| .NET Desktop 10, Visual C++ 2022 | Autodesk's own installer |
| Windows PowerShell 5.1 | `install_powershell.sh`, from Microsoft's own packages |
| A program on the Mac for `adskidmgr:` and `adsk.idmgr:` addresses | `sign_in_handler.sh` |
| 60 GB free, an Autodesk account | you |

## Steps

1. Check that the patches apply to the pinned source: `tool/check_wine_patches.sh`.
2. Build the engine with the `build-engine` workflow, or the same commands on an Intel toolchain, and install it with
   `bodega install <engine.tar.gz> <hostlibs.tar.gz>`. Use a data folder of its own (`BODEGA_HOME`), so that the games you
   have stay on the engine they use.
3. Run [`wine/tests/revit`](../../wine/tests/revit/README.md) on that engine. Every line should say `ok`.
4. `tool/revit/prepare_bottle.sh revit`. .NET takes about an hour.
5. `tool/revit/install_powershell.sh revit`. It ends with a check; don't go on until it says that PowerShell works.
6. `tool/revit/sign_in_handler.sh revit`, and `--remove` when you no longer want it.
7. Download Revit 2027 from your Autodesk account, unpack it in the bottle and run its `Setup.exe` there:
   `bodega run revit 'C:\Autodesk\…\Setup.exe'`.
8. Before the first start, set `UseUDAHomeAsDefault=0` under `[Misc]` in `Revit.ini`: the classic Home page, one of
   Revit's own settings, does not need the web view.
9. Start Revit, sign in, open a small `.rvt` of the same version or older, draw a wall, save as a new file, close, and
   open that file again. Keep `bodega run`'s log at every step that fails.

Revit can stay in memory after its window closes; `bodega stop revit` ends it.

## PowerShell

Two signed programs in Autodesk's installer (`Revit_DictionaryPermissions.exe`, `Revit2027_SamplesAttributes.exe`) load
`System.Management.Automation` 3.0.0.0 from Windows PowerShell. Wine has none, and the installer rolls back when they fail.

`install_powershell.sh` takes it from Microsoft:

| File | From | SHA-256 |
|---|---|---|
| `Win7AndW2K8R2-KB3191566-x64.zip`, WMF 5.1, 65 MB | download.microsoft.com | `f383c34aa65332662a17d95409a2ddedadceda74427e35d05024cd0a6a2fa647` |
| `msdelta.dll`, from Windows 7 SP1 (KB976932), 11 MB | catalog.s.download.windowsupdate.com | `9b57d563ad6535adf6a83da33b3391bb80ac3266f5663077cff0cee43700ef47` |

The package is delta compressed: `wmfextract.cs` has Microsoft's `msdelta.dll` put the files together, inside the bottle, and
checks each against the SHA-256 in Microsoft's index. Nine assemblies go to the bottle's assembly cache, the type files and
module manifests to `WindowsPowerShell\v1.0`, and the engine's values to the registry. No window opens.

`psprobe.cs` then hosts PowerShell as Autodesk's programs do and changes a file's attributes and permissions.
`install_powershell.sh --check revit` repeats only that. Wait for it to pass before Autodesk's installer.

The method and the pinned hashes are those of github.com/Exon833/Autodesk-Revit-Wine (GPL-3.0), where Revit 2027 installed
with them. Here it ran only against a stand-in package on Linux; the hashes were not measured by us. Microsoft writes the
licence terms of these packages for people with a licence of Windows; who installs them decides.

A stand-in that answers in PowerShell's place exists elsewhere. It isn't used: the installer would believe a step ran that
did not.

## Web views

WebView2's graphics process leaves the sign-in and Home windows blank on DXMT. These values, in the bottle, make it draw
without one:

```
reg add "HKCU\Software\Wine\AppDefaults\msedgewebview2.exe" /v CommandLineAppend /t REG_SZ /d "--in-process-gpu --disable-gpu --disable-software-rasterizer" /f
reg add "HKCU\Software\Wine\AppDefaults\AdskAccessUIHost.exe" /v CommandLineAppend /t REG_SZ /d "--in-process-gpu --disable-gpu" /f
```

## Projects outside the bottle

Keep projects in a folder of the Mac, not in the bottle's `C:`. Revit reaches it through the bottle's `Z:` drive, for example
`Z:\Users\<you>\Documents\…\house.rvt`. On 2026-12-30 a 61 MB project was opened there, changed, saved twice (2 to 3 seconds
each), exported to PDF and opened again in a new session with its changes. Larger and workshared projects are untested there.

## Known to be missing or untested

- DXMT as published leaves Metal shared events behind while Revit draws, one or two for each change of view. macOS has 65,535
  for the whole computer; when they run out, programs that use Metal fail until a restart. [`wine/dxmt`](../../wine/dxmt)
  has a patch, which Bodega doesn't install by itself.
- While a video plays, macOS itself leaves some of those events behind, for every program that draws with Metal: Revit lost
  63 in 1.3 minutes of constant drawing, and none without a video. We found no way around it. Restart the Mac now and then;
  `ioclasscount IOSurfaceSharedEvent` says how many there are.
- "Licensing Error: Web browser runtime could not be initialized" comes when the trial notice is closed before its page is
  drawn: 4 of 6 starts, and none of 5 when it was left alone for 12 seconds. Close the message; Revit goes on. Wait for the
  notice to show its text before you close it.
- The first plan of a session waits about 36 seconds while the steel connections load.
- The level of a nested list is lost when a text is saved as RTF.
- The two half circles of the annotation family `M_Door Tag` are drawn mirrored. Half circles drawn in a project, in any
  direction, are right; the cause is unknown. Editing the family without them avoids it.
- Wine's `powershell.exe` is a stand-in without an engine, so installers that run PowerShell scripts skip those steps.
- Autodesk's helper for cloud models, `RevitAccelerator.exe`, ends about two minutes after it starts: it asks Windows for its
  colour theme through `System.Runtime.WindowsRuntime`, which .NET 4.8 doesn't bring into a bottle. Revit goes on without it.
- Cloud models, printing on paper and sessions of many hours are untested.
