# Spec · drop-program

## Why

Adding a program starts inside a bottle: open the bottle, "Add app", pick the file. A program just downloaded is already in front of the user, in the file manager.

## What

- **DP1** A file dragged over the window shows "Drop a Windows program to add it" over the whole window, sidebar included. Over a dialog nothing shows and a drop does nothing, as the dialog is what is asked.
- **DP2** The first dropped file that is a `.exe`, ignoring case, is taken; folders and other files are left out. With none, a message says that only Windows programs can be dropped.
- **DP3** With one ready bottle the Add app dialog of that bottle opens; with several, the user picks the bottle first; with none, a message says to create one. The dialog has the program already chosen and "This is an installer" marked, which the user can change. From there it is the same add flow, the offer of the app's needs included (DA6).

## Out of scope

`.msi` files, which the Add app dialog does not take either; dropping onto Bodega's Dock icon; opening a `.exe` from the file manager with Bodega.

## Dependency

`desktop_drop` (Apache-2.0), 0.8.4: 0.9 needs `cross_file` 0.4, which `file_selector_platform_interface` does not allow yet.

## Verification

Widget tests (`program_drop_test`) send the plugin's own native messages. **By hand, pending:** dragging from the Finder on a Mac and from a file manager on Linux.
