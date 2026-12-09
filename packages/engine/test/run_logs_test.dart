import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'engine_test.dart' show fakeRuntime;

class _GameOpen extends TestMac {
  @override
  List<WineProcess> wineProcesses(String prefix) => [
    (pid: pid, cpu: 0.0, command: r'C:\Games\Relaunched.exe'),
  ];
}

/// M18: old run logs go, at the next launch.
void main() {
  useMac();
  late String tmp;
  late String home;
  late String logs;

  setUp(() async {
    tmp = Directory.systemTemp
        .createTempSync('bodega-logs')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
    final (engine, hostlibs) = await fakeRuntime(tmp, 'engine-l');
    await installRuntime(home, engine, hostlibs);
    await createBottle(home, 'b');
    logs = '$home/bottles/b/logs';
    for (final entry in Directory(logs).listSync()) {
      entry.deleteSync();
    }
  });
  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  /// The stem of a run of minute [n] of a day long gone.
  String run(int n, String label, {bool exit = true, String? pid}) {
    final stem =
        '$logs/2020-01-01T00-${'$n'.padLeft(2, '0')}-00.000000Z-$label';
    File('$stem.log').writeAsStringSync('# argv $label\n');
    if (exit) File('$stem.exit').writeAsStringSync('0\n');
    if (pid != null) File('$stem.pid').writeAsStringSync(pid);
    return stem;
  }

  Future<void> launch() async =>
      exitOf(await runInBottle(home, 'b', 'game', []));

  List<String> names(String suffix) => [
    for (final entry in Directory(logs).listSync())
      if (entry.path.endsWith(suffix)) entry.path.split('/').last,
  ]..sort();

  test('the newest 20 runs stay, with their files', () async {
    final old = [for (var i = 0; i < 25; i++) run(i, 'game', pid: '1\n')];
    await launch();
    expect(names('.log'), hasLength(20));
    // The new run and the 19 newest of the old ones.
    for (final stem in old.take(6)) {
      for (final suffix in ['.log', '.pid', '.exit']) {
        expect(File('$stem$suffix').existsSync(), isFalse, reason: stem);
      }
    }
    expect(File('${old[6]}.log').existsSync(), isTrue);
  });

  test("Bodega's settings runs are counted apart", () async {
    const labels = ['reg', 'pads', 'retina', 'user', 'windows', 'tasklist'];
    final game = run(0, 'game');
    final settings = [for (var i = 1; i < 25; i++) run(i, labels[i % 6])];
    await launch();
    expect(File('$game.log').existsSync(), isTrue);
    // The game, the new run, and 20 of the 24 settings runs.
    expect(names('.log'), hasLength(22));
    for (final stem in settings.take(4)) {
      expect(File('$stem.log').existsSync(), isFalse, reason: stem);
    }
  });

  test('what Bodega did not name stays', () async {
    for (var i = 1; i < 25; i++) {
      run(i, 'game');
    }
    File('$logs/0-notes.log').writeAsStringSync('mine');
    File('$logs/perf/2020.csv').createSync(recursive: true);
    await launch();
    expect(File('$logs/0-notes.log').existsSync(), isTrue);
    expect(File('$logs/perf/2020.csv').existsSync(), isTrue);
  });

  test('an unfinished run of today without a pid stays', () async {
    final quiet = run(0, 'setup', exit: false);
    final old = run(1, 'setup', exit: false);
    File('$old.log').setLastModifiedSync(DateTime(2020));
    for (var i = 2; i < 26; i++) {
      run(i, 'game');
    }
    await launch();
    expect(File('$quiet.log').existsSync(), isTrue);
    expect(File('$old.log').existsSync(), isFalse);
  });

  test('a game that relaunched itself keeps its run', () async {
    final stem = run(0, 'game', pid: '1\nkey\nrelaunched.exe\n');
    for (var i = 1; i < 25; i++) {
      run(i, 'game');
    }
    hostPlatform = _GameOpen();
    await launch();
    expect(File('$stem.log').existsSync(), isTrue);
  });

  test('a run whose process is alive stays', () async {
    // A shell whose command line names the run's log, as a launch's does.
    final stem = run(0, 'game', exit: false);
    final process = await Process.start('/bin/sh', [
      '-c',
      'sleep 30; true',
      '$stem.log',
    ]);
    addTearDown(process.kill);
    File('$stem.pid').writeAsStringSync('${process.pid}\n');
    File('$stem.log').setLastModifiedSync(DateTime(2020));
    for (var i = 1; i < 25; i++) {
      run(i, 'game');
    }
    await launch();
    expect(File('$stem.log').existsSync(), isTrue);
    expect(File('$stem.pid').existsSync(), isTrue);
  });
}
