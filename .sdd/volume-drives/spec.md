# Spec · volume-drives

## Why

A bottle has two drives: `C:`, its own folder, and `Z:`, which is `/`. On the Mac `/` is the sealed system volume, so nothing can be created at `Z:\`.

Some installers propose `<drive>:\Games\<title>`, where the drive is the first fixed one that is not the system's (`GetLogicalDrives`, `GetDriveType` = 3). In a bottle that is `Z:`, and they end with "Setup was unable to create the directory "Z:\Games". Error 5: Access denied" (seen on 2026-11-28, Inno Setup 5.5, exit code 4).

Measured headless with Bodega's Wine 11.0 in a throwaway prefix, the program on an exFAT disk at `/Volumes/<disk>`:

| `dosdevices` | The program's own path | `mkdir <its drive>:\Games\x` |
|---|---|---|
| `c:`, `z:` | `Z:\Volumes\<disk>\…` | fails |
| `c:`, `s:` → the disk, `z:` | `S:\…` | works; `S:` is a fixed drive (3) |

A session already running resolves paths through a letter added later, but does not list it as a drive until it ends.

## What

- **VD1** `HostPlatform.externalVolume(path)` gives the mount point under `/Volumes` that holds `path`, when it is local and writable. Null for the startup disk, disk images mounted read-only and network shares. Null on Linux, where this was not measured.
- **VD2** Before a launch of a program by host path, its volume gets a letter in the bottle: the first free one of `s` to `y`, as a link in `prefix/dosdevices`. A letter that already points to the volume is kept, whatever it is.
- **VD3** An existing entry is never changed, removed or followed, nor is its letter taken: Wine's mount manager owns the `x:` and `x::` of discs. With no letter free the launch goes on without one.
- **VD4** A running session keeps its drives: no letter is added, and the next session's launch adds it.
- **VD5** The run's log says which: `drive s: /Volumes/<disk>`, `drive waits for the next session` or `drive: no letter free`.
- **VD6** Both engines. A failure to add the letter never stops the launch: `drive: <error>`.

## Left out

- Programs on the startup disk: a letter for the home folder would change the Windows path of every game in it.
- An option to turn it off: the link is harmless, and can be deleted.
