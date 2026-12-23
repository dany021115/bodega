# Spec · linux-package-updates

## Why

The app installs its own updates on macOS, Windows and the Linux AppImage. On Linux, copies
installed from the `.deb` or Arch package only show a command for the user to run, even though
the release carries the same package files and signed checksums.

## What

- **LU1** On Linux, when the running copy comes from an installed `bodega` package, the update
  check offers the package for that package manager and `SHA256SUMS-linux`:
  - `.deb` (installed in dpkg): `Bodega-X.Y.Z-linux-amd64.deb`;
  - Arch (installed in pacman): `Bodega-X.Y.Z-arch-x86_64.pkg.tar.zst`.
- **LU2** A package update can be installed from the app only when `pkexec` is on the PATH.
  Without it, the update is not installable and the dialog shows the manual command for that
  package type.
- **LU3** Downloading checks the signature of `SHA256SUMS-linux` and the package's SHA-256
  exactly as the other platforms do. Nothing is installed when either check fails.
- **LU4** Installing a package asks for administrator permission with `pkexec` and runs the
  package manager while Bodega stays open:
  - `.deb`: `/usr/bin/apt-get install -y <file>`;
  - Arch: `/usr/bin/pacman -U --noconfirm <file>`.
  The downloaded package is removed after the package manager succeeds.
- **LU5** After a successful install, Bodega opens `/opt/bodega/bodega` once the old process has
  closed. If the password prompt is dismissed or refused, or the package manager fails, Bodega
  stays open, shows the error, and keeps the downloaded file for another try.
- **LU6** AppImage, macOS, Windows and `.tar.gz` behavior is unchanged. A `.deb` or Arch install
  without `pkexec` gets the matching manual command (`apt` or `pacman`).

## Out of scope

Self-updating `.tar.gz` copies; installing package dependencies outside the package; unattended
updates; AUR or Flatpak packaging.

## Verification

`update_repository_test` covers asset selection for both packages, the manual fallback without
`pkexec`, signed download and SHA-256, both package-manager commands, the restart script,
refused authorization and package-manager failure. `update_dialog_test` and `text_test` cover
the new error wording in both languages. The real password prompt and package install are a
manual check on an installed `.deb` and Arch build.
