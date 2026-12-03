// readme-onboarding RO10: each version in the "Versions inside a release"
// table of `docs/what-bodega-touches.md` must appear in the file its row says
// pins it, so a bump that forgets the docs fails here. It only reads files,
// so it runs on Linux CI too.
import 'dart:io';

import 'package:test/test.dart';

/// The repo's root, from `packages/engine`, where `dart test` runs.
const root = '../..';

const doc = 'docs/what-bodega-touches.md';

/// The rows of the versions table: (component, version, pinning file).
List<(String, String, String)> versionRows(String markdown) {
  final lines = markdown.split('\n');
  final header = lines.indexWhere(
    (line) => line.startsWith('| Platform | Component | Version | Pinned in |'),
  );
  if (header < 0) return [];
  return [
    for (final line
        in lines.skip(header + 2).takeWhile((l) => l.startsWith('|')))
      if (line.split('|').map((cell) => cell.trim()).toList() case [
        _,
        _,
        final component,
        final version,
        final file,
        _,
      ])
        (component, version, file.replaceAll('`', '')),
  ];
}

void main() {
  final rows = versionRows(File('$root/$doc').readAsStringSync());

  test('the docs have a versions table', () {
    expect(rows, isNotEmpty, reason: '$doc lost its versions table');
  });

  for (final (component, version, file) in rows) {
    test('$component $version is what $file pins', () {
      final pinned = File('$root/$file');
      expect(pinned.existsSync(), isTrue, reason: '$file is missing');
      // A whole version: `3.1` must not pass on a file that pins `3.1.1`.
      // ponytail: matched in the whole file, so a row naming another
      // component's version of the same file passes; per-entry matching if
      // that ever bites.
      final whole = RegExp('(?<![0-9.])${RegExp.escape(version)}(?!\\.?[0-9])');
      expect(pinned.readAsStringSync(), matches(whole));
    });
  }
}
