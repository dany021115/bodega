# Spec · importer (`tool/import_fixes.py`)

## GF1 · Three more variables

The env allow-list gains:
- `MVK_CONFIG_SHADER_COMPRESSION_ALGORITHM` and `MVK_CONFIG_SHOULD_MAXIMIZE_CONCURRENT_COMPILATION` (read by Bodega's `libMoltenVK.dylib`);
- `CX_FWD_COMPAT_GL_CTX` (read by Bodega's `winemac.so`).

Its comment says which Bodega file reads each group. It no longer says that `MVK_*` belongs to the arm64 line.

- **Scenario:** detroit-become-human's entry has an `env` step for both `MVK_CONFIG_*` variables, tagged `mac`.
- **Scenario:** tomb-raider-iv-vi-remastered's entry has an `env` step `CX_FWD_COMPAT_GL_CTX=1`, and no `leftOut`.

## GF2 · `file` steps

**What is kept:** a recipe step `{"type": "file", "path": P, "contents": C}` becomes `{"type": "file", "file": P, "data": C, "platforms": ["mac"]}`, when P:
- uses `/` and is relative;
- has no `..` segment and no empty segment;
- starts with `Program Files (x86)/Steam/steamapps/common/` (case kept as upstream wrote it).

Any other path goes to `leftOut`.

- **Scenario:** portal-2's entry has two `file` steps, `.../portal2/cfg/video.txt` and `.../portal2/cfg/autoexec.cfg`, with the recipe's contents byte for byte.
- **Scenario:** a test recipe whose `path` is `../x`, `/x` or `Windows/x` gets no `file` step and names it in `leftOut`.

## GF3 · Steps Bodega already covers

**The rule:** a step on the covered list is dropped, does not go into `leftOut`, and is counted in the report as `covered <what>`.

**The list**, each item with its reason in a comment:
- `environment CX_APPLEGPTK_LIBD3DSHARED_PATH`, any value: Bodega's d3dmetal backend sets it to its own copy (`platform_mac.dart`).
- `environment HB_FIBER_MIRROR`, value `0` only: it turns off a Highball feature that Bodega's Wine does not have.
- `sync`, value `msync` only: msync is Bodega's default on the Mac.

**Scenarios:**
- **diablo-ii-resurrected** has no `leftOut`.
- **forza-horizon-6** has no `leftOut`.
- **A test recipe with `HB_FIBER_MIRROR=1` or `sync: none`** names it in `leftOut`.

## GF4 · Steps not needed by one game

**The rule:** a step listed for one game id is dropped and counted in the report as `not needed <game> <what>`. The list holds one item, with its reason: counter-strike-2's `dxvkconfig`.
- The step names `csgo.exe`, which CS2 does not run.
- Its options are d3d9's.
- Bodega runs CS2 with DXMT.

**Scenarios:**
- **counter-strike-2** has no `leftOut`.
- **A `dxvkconfig` step of any other game** goes to `leftOut`.

## GF5 · `leftOut` instead of `partial`

**What goes in it:** each step that is not kept, covered or not needed adds one label to the entry's `leftOut`, in recipe order:
- an `environment` step: its variable's name;
- a `copy` step: `copy ` and the last segment of its `to`;
- any other: its type.

**The key:** `leftOut` is present only when it is non-empty. The `partial` key is gone.

**Scenarios:**
- **csgo-legacy:** `"leftOut": ["copy d3d9.dll"]`.
- **onimusha-way-of-the-sword-demo:** `"leftOut": ["HB_TSSHIM_ATOMIC64"]`.
- **detroit-become-human:** `"leftOut": ["HB_MVK_LENIENT_INTERFACES"]`.

## GF6 · The report and the result

**The report:** besides today's lines, it prints how many entries leave something out, and the covered and not-needed counts.

**Scenario:** the importer at the pinned commit prints:
- 893 games;
- 9 entries that leave something out (the nine of `proposal.md`);
- `covered` lines for the three covered kinds;
- one `not needed` line.

**The regenerated file:** `fixes_data.dart` differs from today's only in the 16 affected entries.
