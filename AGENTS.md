# Agent notes

Bodega is an open-source launcher for Windows games on Apple Silicon and Linux, and for Nintendo Switch games on the Mac through an emulator the user installs. On the Mac each bottle runs on one of two engines: Bodega's x86_64 Wine under Rosetta 2, or the Native engine, Mach9's arm64 Wine, which the user installs from Backends. For the full project guide (layers, commands, lines not to cross), read `.claude/CLAUDE.md`. Everything in git is in English: code, docs, specs, commit messages, branch names and pull requests (see "Language" there).

## Versioning

- The version lives in `apps/bodega/pubspec.yaml` as `version: X.Y.Z+N` (SemVer).
- Each fix raises the patch number (`Z`), each update or new feature raises the minor number (`Y`), and each breaking change raises the major number (`X`).
- Raise the version once per delivery, to the highest level it needs, with `tool/version.sh bump <patch|minor|major>`.
- Before every commit, and when you finish any fix, update or feature, use the `bump-version` skill and run `tool/version.sh check`. Do not commit if the check fails.
- Docs-only changes (`*.md`, `.sdd/`, `.claude/`) do not raise the version, nor do the website's files: `site/`, `tool/site_test.mjs`, `.github/workflows/pages.yml` and `apps/bodega/test/site_screenshots_test.dart`.

## Tags and releases

- Only the `tag-version` workflow creates `vX.Y.Z` tags. It runs on push to `main`.
- Never create, move or delete tags by hand (`git tag`, `git push --tags`), and never create them from other workflows.
- `release-linux` and `release-macos` upload the release files. Run them by hand, from the tag: pick it in "Use workflow from" (Tags tab). They build that tag, and fail if you run them from a branch.
- **Release notes are what users read in the app's update dialog, as plain text.** Before running the release workflows, once `tag-version` has made the tag, create the release with notes written for users:
  - in Spanish first, under the line `Novedades de Bodega X.Y.Z`, and English after, under `What's new in Bodega X.Y.Z`: from 1.13.0 the app shows only the block of its language, found by those two lines (`notesIn`), and notes without them whole;
  - no Markdown, no pull request titles and no links;
  - where in the app each change is.

  The command is `gh release create vX.Y.Z --title "Bodega X.Y.Z" --notes-file notes.txt`, which makes no tag of its own. The workflows then only upload files to it. If it is missing they create it with just "Bodega X.Y.Z", never with `--generate-notes`.
- Releases live in this repository, and from 1.4.2 the app checks this repository for updates. Both release workflows also copy each release to `dany021115/bodega-releases`, the only place installs up to 1.4.1 look: delete that step once nobody runs them.
- Commit and push still need the user's approval.

## GitHub Actions budget

The repository is public, so standard GitHub-hosted runners cost nothing. Larger runners are billed even here: don't use them. The account is GitHub Free, with 500 MB of artifact storage. When you add or change a workflow:

- Put whatever can be optional behind a boolean `workflow_dispatch` input, off by default (see `smoke` in `release-linux` and `build_engine` in `release-macos`).
- Never chain a macOS job to another workflow: macOS runners are few and slow.
- Give `upload-artifact` `retention-days: 1`, and keep big files out of artifacts where you can.
- Give PR workflows `concurrency` with `cancel-in-progress` and a short `timeout-minutes`.

## Installers

- `Bodega-X.Y.Z-macos-arm64.dmg` (built by `tool/package_macos.sh`)
- `Bodega-X.Y.Z-linux-amd64.deb`
- `Bodega-X.Y.Z-linux-x86_64.tar.gz`
- `Bodega-X.Y.Z-linux-x86_64.AppImage` (the Linux ones are built by `tool/package_linux.sh`)
- `Bodega-X.Y.Z-arch-x86_64.pkg.tar.zst` (Arch; `packaging/arch/build_arch.sh` wraps the `.tar.gz`, and `package_linux.sh` calls it where `makepkg` exists)
