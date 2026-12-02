import 'dart:convert';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'engine_test.dart' show fakeRuntime;
import 'fixes_test.dart' show env, fixes, registry;

/// The fixes file with one opt-in game, Steam app 9, and [partial]: a step
/// left out.
String optInFixes({bool partial = false}) {
  final list = jsonDecode(
    fixes([env('OPT_ONLY', 'yes'), registry('opt')], optIn: true),
  ) as List;
  return jsonEncode([
    {
      ...list.single as Map,
      'leftOut': ?(partial ? ['copy d3d9.dll'] : null),
    },
  ]);
}

void main() {
  late String tmp, home, prefix;
  final shipped = fixesSource;

  setUp(() async {
    tmp = Directory.systemTemp
        .createTempSync('bodega-editable')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
    hostPlatform = const TestMac();
    final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
    await installRuntime(home, engine, hostlibs);
    await createBottle(home, 'b');
    prefix = '$home/bottles/b/prefix';
    final steam = '$prefix/drive_c/Program Files (x86)/Steam';
    File('$steam/steam.exe').createSync(recursive: true);
    File('$steam/steamapps/appmanifest_9.acf')
      ..createSync(recursive: true)
      ..writeAsStringSync('"appid" "9"\n"name" "Game"\n"StateFlags" "4"');
  });

  tearDown(() {
    fixesSource = shipped;
    hostPlatform = HostPlatform.detect();
    Directory(tmp).deleteSync(recursive: true);
  });

  Map<String, String> lastEnv() => {
    for (final line in File('$prefix/last-env').readAsLinesSync())
      if (line.indexOf('=') case final at when at > 0)
        line.substring(0, at): line.substring(at + 1),
  };

  List<String> regLog() {
    final file = File('$prefix/reg.log');
    return !file.existsSync()
        ? []
        : [
            for (final line in file.readAsLinesSync())
              if (line.contains(r'HKCU\Software\Game')) line,
          ];
  }

  group('ES2 which steps run', () {
    GameFix only(String source) {
      fixesSource = source;
      return gameFix('game');
    }

    test('an opt-in fix runs only when offered and opted in', () {
      final fix = only(optInFixes());
      expect(fix.optInOffered, isTrue);
      expect(fix.stepsFor(optedIn: false), isEmpty);
      expect(fix.active, isEmpty);
      expect(fix.stepsFor(optedIn: true), hasLength(2));
    });

    test('a partial one is never offered', () {
      final fix = only(optInFixes(partial: true));
      expect(fix.optInOffered, isFalse);
      expect(fix.stepsFor(optedIn: true), isEmpty);
    });

    test('a fix that is no opt-in runs either way', () {
      final fix = only(fixes([env('ALWAYS', '1')]));
      expect(fix.stepsFor(optedIn: false), hasLength(1));
      expect(fix.stepsFor(optedIn: true), hasLength(1));
    });

    test('the shipped data: Half-Life 2 is offered, RaceRoom is partial', () {
      fixesSource = shipped;
      expect(gameFix('half-life-2').optInOffered, isTrue);
      expect(gameFix('raceroom-racing-experience').partial, isTrue);
      expect(gameFix('raceroom-racing-experience').leftOut, ['copy d3d9.dll']);
      expect(gameFix('raceroom-racing-experience').optInOffered, isFalse);
    });
  });

  group('ES3 opting in', () {
    test('on: saved, planned, launched; off: deleted and gone', () async {
      fixesSource = optInFixes();
      await exitOf(await openApp(home, 'b', key: 'steam:9'));
      expect(lastEnv(), isNot(contains('OPT_ONLY')));
      expect(regLog(), isEmpty);

      await setGameOptIn(home, 'b', 'steam:9', on: true);
      expect(bottleSettings(home, 'b').optIn, {'steam:9'});
      expect(
        File('$home/bottles/b/settings.json').readAsStringSync(),
        contains('"optIn"'),
      );
      final plan = await gamePlan(home, 'b', 'steam:9');
      expect(plan.optIn, isTrue);
      expect(plan.env, containsPair('OPT_ONLY', 'yes'));
      expect(plan.registry, hasLength(1));
      await exitOf(await openApp(home, 'b', key: 'steam:9'));
      expect(lastEnv(), containsPair('OPT_ONLY', 'yes'));
      expect(regLog().where((l) => l.contains('add')), isNotEmpty);

      await setGameOptIn(home, 'b', 'steam:9', on: false);
      expect(bottleSettings(home, 'b').optIn, isEmpty);
      expect(
        File('$home/bottles/b/settings.json').readAsStringSync(),
        isNot(contains('"optIn"')),
      );
      expect(regLog().where((l) => l.contains('delete')), isNotEmpty);
      await exitOf(await openApp(home, 'b', key: 'steam:9'));
      expect(lastEnv(), isNot(contains('OPT_ONLY')));
    });

    test('a fix that is not offered cannot be taken', () async {
      fixesSource = optInFixes(partial: true);
      await expectLater(
        setGameOptIn(home, 'b', 'steam:9', on: true),
        throwsA(isA<BadChoice>()),
      );
      fixesSource = fixes([env('ALWAYS', '1')]);
      await expectLater(
        setGameOptIn(home, 'b', 'steam:9', on: true),
        throwsA(isA<BadChoice>()),
      );
      await expectLater(
        setGameOptIn(home, 'b', 'steam:404', on: true),
        throwsA(isA<AppNotFound>()),
      );
    });

    test('turning the configuration off deletes the opt-in values', () async {
      fixesSource = optInFixes();
      await setGameOptIn(home, 'b', 'steam:9', on: true);
      await setGameConfig(home, 'b', 'steam:9', on: false);
      expect(regLog().where((l) => l.contains('delete')), isNotEmpty);
    });
  });

  test('ES5 a program\'s backend', () {
    expect(programBackend(home, 'b', 'game.exe'), isNull);
    setBackend(home, 'b', 'dxmt', exe: 'Game.EXE');
    expect(programBackend(home, 'b', r'C:\x\game.exe'), 'dxmt');
    setBackend(home, 'b', 'auto', exe: 'game.exe');
    expect(programBackend(home, 'b', 'game.exe'), isNull);
  });

  test('the bottle\'s variables', () {
    expect(bottleSettings(home, 'b').env, isEmpty);
    setBottleOptions(home, 'b', env: {'A': '1'});
    expect(bottleSettings(home, 'b').env, {'A': '1'});
  });

  group('ES6 hidden apps', () {
    test('a hidden Steam game is listed and comes back', () {
      expect(bottleApps(home, 'b').map((a) => a.key), contains('steam:9'));
      hideApp(home, 'b', 'steam:9');
      expect(
        bottleApps(home, 'b').map((a) => a.key),
        isNot(contains('steam:9')),
      );
      expect(
        [for (final app in hiddenApps(home, 'b')) (app.key, app.title)],
        [('steam:9', 'Game')],
      );
      showApp(home, 'b', 'steam:9');
      expect(bottleApps(home, 'b').map((a) => a.key), contains('steam:9'));
      expect(hiddenApps(home, 'b'), isEmpty);
    });

    test('a key that is not hidden, and a forgotten program', () {
      expect(() => showApp(home, 'b', 'steam:9'), throwsA(isA<AppNotFound>()));
      final exe = File('$prefix/drive_c/Games/mine.exe')
        ..createSync(recursive: true);
      addApp(home, 'b', 'Mine', exe.path);
      final key = bottleApps(
        home,
        'b',
      ).firstWhere((a) => a.title == 'Mine').key;
      hideApp(home, 'b', key);
      expect(hiddenApps(home, 'b'), isEmpty);
    });
  });
}
