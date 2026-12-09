import 'dart:async';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

void main() {
  late String home;
  // Each fake run's process group, killed in tearDown if a test left it alive.
  final groups = <int>[];

  setUp(() {
    final dir = Directory.systemTemp.createTempSync('bodega');
    home = dir.resolveSymbolicLinksSync();
    Directory('$home/bottles/demo/logs').createSync(recursive: true);
  });

  tearDown(() {
    for (final group in groups) {
      Process.runSync('kill', ['-KILL', '--', '-$group']);
    }
    groups.clear();
    Directory(home).deleteSync(recursive: true);
  });

  /// A fake app run: a `sh` leader with a `sleep` child, detached, with the
  /// `.pid` file the launch would write. Returns its log path.
  Future<String> fakeRun(String key, String stamp) async {
    final log = '$home/bottles/demo/logs/$stamp-$key.log';
    File(log).writeAsStringSync('');
    final process = await Process.start('/bin/sh', [
      '-c',
      'sleep 60; :',
      'bodega',
      log,
    ], mode: ProcessStartMode.detached);
    groups.add(
      int.parse(
        (Process.runSync('ps', ['-o', 'pgid=', '-p', '${process.pid}']).stdout
                as String)
            .trim(),
      ),
    );
    File(log.replaceFirst(RegExp(r'\.log$'), '.pid'))
        .writeAsStringSync('${process.pid}\n$key\n');
    return log;
  }

  int pidOf(String log) => int.parse(
    File(log.replaceFirst(RegExp(r'\.log$'), '.pid')).readAsLinesSync().first,
  );

  // Not `kill -0`, which also answers for a process that ended (a zombie).
  bool alive(int pid) {
    final state =
        (Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']).stdout as String)
            .trim();
    return state.isNotEmpty && !state.startsWith('Z');
  }

  test(
    'stopApp ends only its run and runningApps lists the live one',
    () async {
      final logA = await fakeRun('app-a', '2026-01-01T00-00-00');
      final logB = await fakeRun('app-b', '2026-01-01T00-00-01');

      expect(
        runningApps(home, 'demo').map((app) => app.key),
        unorderedEquals(['app-a', 'app-b']),
      );

      final clock = Stopwatch()..start();
      await stopApp(logA);

      expect(
        clock.elapsed,
        lessThan(const Duration(seconds: 4)),
        reason: 'a run that ended on SIGTERM is not waited for',
      );
      expect(alive(pidOf(logA)), isFalse, reason: 'the stopped run is gone');
      expect(runningApps(home, 'demo').map((app) => app.log), [
        logB,
      ], reason: 'only the other run is listed');
      expect(alive(pidOf(logB)), isTrue, reason: 'the other run stays alive');
    },
  );

  File exitFile(String log) =>
      File(log.replaceFirst(RegExp(r'\.log$'), '.exit'));

  group('a run that is stopped ends', () {
    test(
      'stopApp kills the shell that writes .exit, so it writes it',
      () async {
        final log = await fakeRun('blur.exe', '2026-01-01T00-00-00');
        final ended = exitOf(log);
        await stopApp(log);
        expect(await ended.timeout(const Duration(seconds: 2)), 143);
        expect(File(log).readAsStringSync(), contains('# exit=143'));
      },
    );

    test('an exit code the run did write stays', () async {
      final log = await fakeRun('blur.exe', '2026-01-01T00-00-00');
      exitFile(log).writeAsStringSync('7\n');
      await stopApp(log);
      expect(await exitOf(log), 7);
    });

    test('a code the shell writes while it is stopped stays', () async {
      final log = '$home/bottles/demo/logs/2026-01-01T00-00-00-a.log';
      File(log).writeAsStringSync('');
      final process = await Process.start('/bin/sh', [
        '-c',
        r'trap "echo 5 >\"$2\"; exit 5" TERM; sleep 60 & wait',
        'bodega',
        log,
        exitFile(log).path,
      ], mode: ProcessStartMode.detached);
      groups.add(
        int.parse(
          (Process.runSync('ps', ['-o', 'pgid=', '-p', '${process.pid}']).stdout
                  as String)
              .trim(),
        ),
      );
      File(log.replaceFirst(RegExp(r'\.log$'), '.pid'))
          .writeAsStringSync('${process.pid}\na.exe\n');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await stopApp(log);
      expect(await exitOf(log), 5);
      expect(File(log).readAsStringSync(), isNot(contains('143')));
    });

    test('a run killed from outside Bodega ends too', () async {
      final log = await fakeRun('blur.exe', '2026-01-01T00-00-00');
      final ended = exitOf(log);
      Process.runSync('kill', ['-KILL', '--', '-${groups.single}']);
      expect(await ended.timeout(const Duration(seconds: 8)), 137);
    });

    test('Stop on a run that already died ends it', () async {
      final log = await fakeRun('blur.exe', '2026-01-01T00-00-00');
      Process.runSync('kill', ['-KILL', '--', '-${groups.single}']);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await stopApp(log);
      expect(await exitOf(log).timeout(const Duration(seconds: 1)), 137);
    });

    test('a live run never ends by itself', () async {
      final log = await fakeRun('blur.exe', '2026-01-01T00-00-00');
      await expectLater(
        exitOf(log).timeout(const Duration(seconds: 7)),
        throwsA(isA<TimeoutException>()),
      );
      expect(exitFile(log).existsSync(), isFalse);
    });

    test('a run without a .pid yet is waited for', () async {
      final log = '$home/bottles/demo/logs/2026-01-01T00-00-00-reg.log';
      File(log).writeAsStringSync('');
      await expectLater(
        exitOf(log).timeout(const Duration(seconds: 6)),
        throwsA(isA<TimeoutException>()),
      );
      exitFile(log).writeAsStringSync('0\n');
    });
  });
}
