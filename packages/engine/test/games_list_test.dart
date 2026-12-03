import 'dart:convert';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

/// GL1–GL4: `docs/games.md` is `gamesMarkdown()`, in the app's words.
void main() {
  // `dart test` runs in packages/engine.
  const doc = '../../docs/games.md';
  const regenerate =
      'regenerate it from packages/engine with '
      '`dart run bin/bodega.dart fix markdown > ../../docs/games.md`';

  test('docs/games.md is what the engine generates (GL4)', () {
    expect(
      File(doc).readAsStringSync(),
      gamesMarkdown(),
      reason: 'docs/games.md is stale: $regenerate',
    );
  });

  test("the words are the app's English ones (GL2)", () {
    final arb = jsonDecode(
      File('../../apps/bodega/lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final MapEntry(:key, :value) in gameWords.entries) {
      expect(value, arb[key], reason: key);
    }
  });

  test('a row per game, sorted by title without case, each with its '
      'rating and status (GL1)', () {
    final rows = gamesMarkdown()
        .split('\n')
        .where((line) => line.startsWith('| ') && !line.startsWith('| Game'))
        .toList();
    expect(rows, hasLength(gameFixes().length));
    final titles = [for (final game in gameFixes()) game.title.toLowerCase()]
      ..sort();
    expect(rows.first.toLowerCase(), contains(titles.first.split(':').first));
    final ratings = {
      for (final key in [
        'gamesRatingWorks',
        'gamesRatingPlayable',
        'gamesRatingBroken',
        'gamesRatingBlocked',
        'gamesRatingNone',
      ])
        gameWords[key],
    };
    for (final row in rows) {
      final cells = row.split(RegExp(r'(?<!\\)\|'));
      // '', game, rating, status, anti-cheat, reports, Mac version, ''.
      expect(cells, hasLength(8), reason: row);
      expect(ratings, contains(cells[2].trim()), reason: row);
    }
  });

  test("a game with a Steam id links to its store page; the only links are "
      "Steam's store and highball-db (GL3)", () {
    final text = gamesMarkdown();
    final steam = gameFixes().firstWhere((game) => game.steam != null);
    expect(
      text,
      contains('](https://store.steampowered.com/app/${steam.steam}/)'),
    );
    for (final match in RegExp(r'https?://[^)\s]+').allMatches(text)) {
      expect(
        match[0],
        anyOf(
          startsWith('https://store.steampowered.com/app/'),
          'https://github.com/gauthierpiarrette/highball-db',
        ),
      );
    }
  });

  group('with made-up games', () {
    final shipped = fixesSource, shippedBodegas = bodegaFixesSource;
    tearDown(() {
      fixesSource = shipped;
      bodegaFixesSource = shippedBodegas;
    });

    Map<String, Object?> game(String title, Map<String, Object?> fields) => {
      'id': title.toLowerCase().replaceAll(RegExp('[^a-z]'), '-'),
      'title': title,
      'steam': null,
      'status': 'community',
      'optIn': false,
      'steps': <Object?>[],
      'notes': <String>[],
      'knownIssues': <Object?>[],
      'source': 'db/games/x.json',
      'verified': null,
      ...fields,
    };

    test('sorted by title without case, each in the app\'s words, and '
        'Markdown in a title escaped (GL1–GL3)', () {
      bodegaFixesSource = '[]';
      fixesSource = jsonEncode([
        game('beta | *Remake*', {
          'steam': 42,
          'reports': {'count': 3, 'median': 4, 'last': '2026-11-11'},
          'nativeMac': true,
        }),
        game('Alpha_[One]', {
          'status': 'blocked',
          'antiCheat': {
            'names': ['Vanguard'],
            'verdict': 'blocked',
          },
        }),
        game('Gamma', {
          'antiCheat': {
            'names': ['Easy Anti-Cheat'],
            'verdict': 'warning',
          },
          'reports': {'count': 1, 'median': 2, 'last': '2026-10-01'},
        }),
        // GL2: a median of 3, and no reports at all.
        game('Delta', {
          'reports': {'count': 2, 'median': 3, 'last': '2026-09-09'},
        }),
        game('Epsilon', {}),
      ]);
      final rows = gamesMarkdown()
          .split('\n')
          .where((line) => line.startsWith('| ') && !line.startsWith('| Game'))
          .toList();
      expect(rows, [
        r"| Alpha\_\[One\] | Blocked | Won't run | Vanguard: online play won't "
            'work on the Mac. |  |  |',
        r'| [beta \| \*Remake\*](https://store.steampowered.com/app/42/) | '
            'Works | Community |  | 3, the last on 2026-11-11 | Yes |',
        '| Delta | Playable | Community |  | 2, the last on 2026-09-09 |  |',
        '| Epsilon | No reports | Community |  |  |  |',
        '| Gamma | Broken | Community | Easy Anti-Cheat: online play may not '
            'work on the Mac. | 1, the last on 2026-10-01 |  |',
      ]);
      expect(gamesMarkdown(), contains('The 5 games'));
    });
  });
}
