# Spec · engine (`packages/engine`)

## GF7 · The `file` step kind

**Parsing:** `FixStep.fromJson` accepts type `file`, with `file` (the path under `drive_c`, `/`-separated) and `data` (the contents). The step is refused with `CorruptData` when:
- `file` or `data` is missing;
- `file` is absolute, has a `..` or empty segment, or contains `\`.

**`CX_` is Rosetta-only:** `forRosettaOnly` adds the prefix `CX_`, since Mach9's Wine is not CrossOver's tree.

**Scenarios:**
- A data entry with `{"type": "file", "file": "Program Files (x86)/Steam/steamapps/common/G/a.cfg", "data": "x\n", "platforms": ["mac"]}` parses.
- The same with `"file": "../a.cfg"` is `CorruptData`.
- A Mach9 bottle's launch leaves out `CX_FWD_COMPAT_GL_CTX`, and its log says so (PE6).

## GF8 · Never at launch

**The rule:** `GameFix.stepsFor` leaves out `file` steps, as it leaves out `ini`. A fix with only `file` steps does not need the launch environment.

- **Scenario:** portal-1's launch sets no variable from its fix, and `needsLaunchEnv` is false.

## GF9 · Where a `file` step stands

**The states:** `fixStepState` of a `file` step is:
- `noFile` when the file's folder is not in the prefix. Every segment is found without case, as Steam games are found.
- `applied` when the file is there with exactly `data`'s bytes (UTF-8).
- `notApplied` otherwise: missing, or different.

**Links:** a folder or file that resolves out of the bottle's `prefix` is `UnexpectedLink`. Nothing is followed through `dosdevices`.

**Scenarios:**
- A prefix without the game folder: `noFile`.
- The folder without the file: `notApplied`.
- The file with other contents: `notApplied`.
- The file with the step's contents: `applied`.
- The folder is a link to `/tmp`: `UnexpectedLink`.

## GF10 · Applying it

**What `applyFixSettings(home, bottle, fixId)` applies:** the fix's `file` steps that this host applies, besides its `ini` steps.
- It is refused with `BottleOpen` while the bottle's server runs.
- A step whose folder is not there is `MissingFile` of the folder, and the other steps are not applied. Every step is checked before any is written.
- A step already applied is left alone.
- A file there with other contents is first copied to `<file>.bodega-backup`, unless that backup is already there: the first one is the user's.
- The data is written to `<file>.bodega-tmp` and renamed over the file.

**Scenarios:**
- portal-2 applied on a fresh install writes both files, and makes no backup.
- An `autoexec.cfg` with the user's own lines is kept as `autoexec.cfg.bodega-backup`, and the new one has the recipe's lines.
- Applying again changes nothing, and keeps the first backup.
- With the game folder missing: `MissingFile`, and no file is written.

## GF11 · Needs, the plan and the CLI

**`SettingNeed`:** it gains `String? path`, the file's path relative to `steamapps/common/` for a `file` step. For a `file` step, `section` and `name` are empty and `value` is the data.

**`appNeeds`:** it lists a fix's `file` steps after its `ini` steps.

**The plan:** `GamePlan`'s user-applied steps (today `ini`) include the `file` steps, and the field is renamed to say so.

**`bodega deps check`:** a `file` need prints `file <path> applied`, `file <path> not applied` or `file <path> no folder yet: install the game`.

- **Scenario:** `deps check` on a bottle with Portal 2 installed, before Apply, prints two `file Portal 2/portal2/cfg/... not applied` lines.

## GF12 · `leftOut`

**The field:** `GameFix.leftOut` (`List<String>`) comes from the data's `leftOut`, empty when absent. `GameFix.partial` is `leftOut.isNotEmpty`, and `optInOffered` keeps its meaning.

**Scenarios:**
- raceroom-racing-experience's opt-in fix is still not offered, and its `leftOut` is `["copy d3d9.dll"]`.
- Bodega's own fixes (`bodega_fixes_data.dart`) have an empty `leftOut`.
