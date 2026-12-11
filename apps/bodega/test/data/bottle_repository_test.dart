import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bodega/data/repository/bottle_repository_impl.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/bottle_step.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/native_option.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';
import '_mach9.dart';

/// A PE with [machine] as its whole content: all the engine reads of one
/// before the bottle's list says which engine its program needs (AA1).
List<int> _pe(int machine) {
  final header = ByteData(70)
    ..setUint8(0, 0x4D)
    ..setUint8(1, 0x5A)
    ..setUint32(60, 64, Endian.little)
    ..setUint8(64, 0x50)
    ..setUint8(65, 0x45)
    ..setUint16(68, machine, Endian.little);
  return header.buffer.asUint8List();
}

void main() {
  late Directory home;
  late Directory bottle;
  late BottleRepositoryImpl repository;

  setUp(() {
    home = Directory.systemTemp.createTempSync('bodega-bottles');
    addTearDown(() => home.deleteSync(recursive: true));
    bottle = Directory('${home.path}/bottles/steam')
      ..createSync(recursive: true);
    Directory('${bottle.path}/logs').createSync();
    File('${bottle.path}/settings.json').writeAsStringSync(
      jsonEncode({
        'backend': 'wine',
        'sync': 'none',
        'programs': {
          'steam.exe': {'backend': 'dxvk'},
          'only-env.exe': {
            'env': {'A': '1'},
          },
        },
      }),
    );
    File('${bottle.path}/logs/a.log').writeAsStringSync('hello\n');
    File('${bottle.path}/logs/a.exit').writeAsStringSync('42\n');
    repository = BottleRepositoryImpl(TestHome(home.path));
  });

  test('the detail, leaving out programs with no backend', () async {
    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));

    expect(detail.backend, 'wine');
    expect(detail.sync, 'none');
    expect(detail.exceptions, const [
      ProgramBackend(exe: 'steam.exe', backend: 'dxvk'),
    ]);
    expect(detail.logs.single.name, 'a.log');
    expect(detail.logs.single.exitCode, 42);
    expect(detail.installedBackends, ['wine']);
    expect(detail.ready, isFalse);
    expect(detail.apps, isEmpty);
  });

  test('removing an exception leaves the others', () async {
    await repository.setBackend('steam', 'auto', exe: 'steam.exe');

    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));
    expect(detail.exceptions, isEmpty);
    expect(detail.backend, 'wine');
  });

  test('a log gives its last 2,000 lines, whatever bytes it has', () async {
    final log = File('${bottle.path}/logs/big.log');
    final sink = log.openWrite();
    for (var line = 0; line < 2500; line++) {
      sink.writeln('line $line');
    }
    sink.add([0xFF, 0xFE, 0x0A]);
    await sink.close();

    final lines = (await repository.logLines(log.path))
        .getOrElse((error) => fail('$error'));

    expect(lines, hasLength(2000));
    expect(lines.first, 'line 501');
    expect(lines[lines.length - 2], 'line 2499');
  });

  test('an unknown bottle is bottleNotFound, with the engine\'s text as detail '
      '(E10)', () async {
    expect(
      (await repository.detail('missing')).getLeft().toNullable(),
      const AppError.bottleNotFound(
        'missing',
        detail: 'the bottle missing does not exist',
      ),
    );
  });

  test('the detail brings the applications of the bottle', () async {
    File('${bottle.path}/prefix/drive_c/A/a.exe').createSync(recursive: true);
    File('${bottle.path}/prefix/drive_c/B/b.exe').createSync(recursive: true);
    File('${bottle.path}/apps.json').writeAsStringSync(
      jsonEncode({
        'apps': [
          {'id': 'custom', 'title': 'A', 'exe': 'A/a.exe', 'args': []},
          {'id': 'custom', 'title': 'B', 'exe': 'B/b.exe', 'args': []},
        ],
      }),
    );

    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));

    expect(detail.apps.map((app) => app.key), ['a/a.exe', 'b/b.exe']);
    expect(detail.apps.first.bottle, 'steam');
    expect(detail.apps.first.iconPath, isNull);
  });

  test('an ARM64 program of the bottle says so in its detail (AA1)', () async {
    File('${bottle.path}/prefix/drive_c/A/arm.exe')
      ..createSync(recursive: true)
      ..writeAsBytesSync(_pe(0xAA64));
    File('${bottle.path}/prefix/drive_c/B/b.exe')
      ..createSync(recursive: true)
      ..writeAsBytesSync(_pe(0x8664));
    File('${bottle.path}/apps.json').writeAsStringSync(
      jsonEncode({
        'apps': [
          {'id': 'custom', 'title': 'Arm', 'exe': 'A/arm.exe', 'args': []},
          {'id': 'custom', 'title': 'B', 'exe': 'B/b.exe', 'args': []},
        ],
      }),
    );

    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));

    expect(
      {for (final app in detail.apps) app.title: app.arm64},
      {'Arm': true, 'B': false},
    );
  });

  test('hiding an application takes it out', () async {
    File('${bottle.path}/prefix/drive_c/A/a.exe').createSync(recursive: true);
    File('${bottle.path}/apps.json').writeAsStringSync(
      jsonEncode({
        'apps': [
          {'id': 'custom', 'title': 'A', 'exe': 'A/a.exe', 'args': []},
        ],
      }),
    );

    await repository.hideApp('steam', 'a/a.exe');

    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));
    expect(detail.apps, isEmpty);
  });

  test('an application taken out of the library stays in the bottle', () async {
    File('${bottle.path}/prefix/drive_c/A/a.exe').createSync(recursive: true);
    File('${bottle.path}/apps.json').writeAsStringSync(
      jsonEncode({
        'apps': [
          {'id': 'custom', 'title': 'A', 'exe': 'A/a.exe', 'args': []},
        ],
      }),
    );

    (await repository.setInLibrary(
      'steam',
      'a/a.exe',
      false,
    )).getOrElse((error) => fail('$error'));

    final detail = (await repository.detail('steam'))
        .getOrElse((error) => fail('$error'));
    expect(detail.apps.single.key, 'a/a.exe');
    expect(detail.apps.single.inLibrary, isFalse);
  });

  test('renaming moves the bottle to its new name', () async {
    (await repository.renameBottle(
      'steam',
      'games',
    )).getOrElse((error) => fail('$error'));

    final detail = (await repository.detail('games'))
        .getOrElse((error) => fail('$error'));
    expect(detail.name, 'games');
    expect(Directory('${home.path}/bottles/steam').existsSync(), isFalse);
  });

  test('duplicating copies the bottle and keeps the first', () async {
    (await repository.duplicateBottle(
      'steam',
      'steam-copy',
    )).getOrElse((error) => fail('$error'));

    for (final name in ['steam', 'steam-copy']) {
      final detail = (await repository.detail(name))
          .getOrElse((error) => fail('$error'));
      expect(detail.name, name);
    }
    // The name is taken now.
    expect(
      (await repository.duplicateBottle('steam', 'steam-copy')).isLeft(),
      isTrue,
    );
  });

  test(
    'exporting then importing makes the bottle again, never over one',
    () async {
      Directory('${bottle.path}/prefix').createSync();
      final out = Directory.systemTemp.createTempSync('bodega-export');
      addTearDown(() => out.deleteSync(recursive: true));
      final file = '${out.path}/steam.tar.gz';
      (await repository.exportBottle(
        'steam',
        file,
      )).getOrElse((error) => fail('$error'));
      expect(File(file).existsSync(), isTrue);

      final name = (await repository.importBottle(file))
          .getOrElse((error) => fail('$error'));
      expect(name, 'steam-2');
      expect(Directory('${home.path}/bottles/steam').existsSync(), isTrue);
      expect(
        Directory('${home.path}/bottles/steam-2/prefix').existsSync(),
        isTrue,
      );

      File(file).writeAsStringSync('not an archive');
      final bad = await repository.importBottle(file);
      expect(
        bad.match((error) => error, (_) => fail('it is not a bottle')),
        isA<BadBottleArchiveError>(),
      );
    },
  );

  group('MA4 Mach9 bottles', () {
    useHost(() => const Mach9Mac());

    test('the list and the detail say the runtime; Mono and the graphics '
        'follow it', () async {
      readyBottle(home.path, 'native', mach9: true);

      final bottles = (await repository.list()).getOrElse((e) => fail('$e'));
      expect(
        {for (final b in bottles) b.name: b.runtime},
        {'steam': RuntimeKind.bodega, 'native': RuntimeKind.mach9},
      );

      var detail = (await repository.detail('native'))
          .getOrElse((error) => fail('$error'));
      expect(detail.runtime, RuntimeKind.mach9);
      expect(detail.monoMissing, isTrue);
      expect(detail.installedBackends, isEmpty);

      fakeMach9Runtime(home.path);
      detail = (await repository.detail('native'))
          .getOrElse((error) => fail('$error'));
      expect(detail.installedBackends, ['wine', 'dxmt', 'mtld3d']);

      final steam = (await repository.detail('steam'))
          .getOrElse((error) => fail('$error'));
      expect(steam.runtime, RuntimeKind.bodega);
      expect(steam.monoMissing, isFalse);
    });

    // MA11: end to end on a fake Mach9 runtime.
    test('create(runtime: mach9) makes the prefix, then Windows, graphics '
        'and Mono, in that order', () async {
      final rt = fakeMach9Runtime(home.path);
      final steps = <BottleStep>[];

      final made = await repository.create(
        'native',
        windows: 'win10',
        backend: 'dxmt',
        runtime: RuntimeKind.mach9,
        onStep: steps.add,
      );

      expect(made.isRight(), isTrue, reason: '$made');
      expect(steps, [BottleStep.prefix, BottleStep.mono]);
      final prefix = '${home.path}/bottles/native/prefix';
      expect(File('$prefix/winecfg.log').readAsStringSync(), contains('win10'));
      expect(
        File('$prefix/msi-args').readAsStringSync().trim(),
        'msiexec /i ${Directory(rt).resolveSymbolicLinksSync()}'
        '/wine-mono-11.3.0-x86.msi /qn',
      );
      final detail = (await repository.detail('native'))
          .getOrElse((error) => fail('$error'));
      expect(detail.runtime, RuntimeKind.mach9);
      expect(detail.backend, 'dxmt');
      expect(detail.windows, 'win10');
      expect(detail.monoMissing, isFalse);
      expect(detail.ready, isTrue);
    });

    test('PA1 the retina mode is kept and read back', () async {
      fakeMach9Runtime(home.path);
      readyBottle(home.path, 'native', mach9: true);
      Future<RetinaMode> retina() async =>
          (await repository.detail('native'))
              .getOrElse((error) => fail('$error'))
              .retina;
      expect(await retina(), RetinaMode.auto);
      expect(
        (await repository.setRetina('native', RetinaMode.off)).isRight(),
        isTrue,
      );
      expect(await retina(), RetinaMode.off);
    });

    test('PA2 an app\'s native options reach its library entry', () async {
      fakeMach9Runtime(home.path);
      final dir = readyBottle(home.path, 'native', mach9: true);
      File('$dir/prefix/drive_c/G/game.exe').createSync(recursive: true);
      engine.addApp(home.path, 'native', 'Game', 'G/game.exe');
      final key = engine.bottleApps(home.path, 'native').single.key;
      const options = {
        NativeOption.largeAddressAware,
        NativeOption.strictCodeTracking,
        NativeOption.fullX87Precision,
      };
      for (final option in options) {
        expect(
          (await repository.setNativeOption(
            'native',
            key,
            option,
            true,
          )).isRight(),
          isTrue,
        );
      }
      final app = (await repository.detail('native'))
          .getOrElse((error) => fail('$error'))
          .apps
          .single;
      expect(app.nativeEngine, isTrue);
      expect(app.nativeOptions, options);
    });

    test('PA8, EM3 a Rosetta bottle moves to the Native engine, and '
        'back', () async {
      readyBottle(home.path, 'Games');
      final before = (await repository.detail('Games'))
          .getOrElse((error) => fail('$error'));
      expect(before.nativeInstalled, isFalse);
      fakeMach9Runtime(home.path);
      final steps = <NativeMoveStep>[];
      final again = await repository.moveTo(
        'Games',
        RuntimeKind.mach9,
        steps.add,
      );
      expect(again.isRight(), isTrue, reason: '$again');
      expect(steps, NativeMoveStep.values);
      final after = (await repository.detail('Games'))
          .getOrElse((error) => fail('$error'));
      expect(after.runtime, RuntimeKind.mach9);
      expect(after.nativeInstalled, isTrue);
      expect(after.monoMissing, isFalse);
      fakeRosettaRuntime(home.path);
      final back = await repository.moveTo('Games', RuntimeKind.bodega, (_) {});
      expect(back.isRight(), isTrue, reason: '$back');
      final rosetta = (await repository.detail('Games'))
          .getOrElse((error) => fail('$error'));
      expect(rosetta.runtime, RuntimeKind.bodega);
    });

    test('installMono puts Mono back in a Mach9 bottle', () async {
      fakeMach9Runtime(home.path);
      readyBottle(home.path, 'native', mach9: true);

      expect((await repository.installMono('native')).isRight(), isTrue);
      final detail = (await repository.detail('native'))
          .getOrElse((error) => fail('$error'));
      expect(detail.monoMissing, isFalse);
    });

    test(
      'create(runtime: mach9) without the runtime is runtimeNotInstalled',
      () async {
        expect(
          (await repository.create(
            'native',
            runtime: RuntimeKind.mach9,
          )).getLeft().toNullable(),
          isA<RuntimeNotInstalledError>(),
        );
        expect(Directory('${home.path}/bottles/native').existsSync(), isFalse);
      },
    );
  });

  group('AE7 editApp', () {
    const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
    late String key;

    setUp(() {
      File('${bottle.path}/prefix/drive_c/G/setup.exe')
          .createSync(recursive: true);
      engine.addApp(home.path, 'steam', 'setup', 'G/setup.exe', args: ['-own']);
      key = engine.bottleApps(home.path, 'steam').single.key;
    });

    Future<LibraryApp> app() async =>
        (await repository.detail('steam'))
            .getOrElse((error) => fail('$error'))
            .apps
            .single;

    test('an app without edits is as it came', () async {
      final it = await app();
      expect((it.title, it.ownTitle), ('setup', 'setup'));
      expect(it.args, ['-own']);
      expect(it.editableArgs, ['-own']);
      expect(it.ownArgs, ['-own']);
      expect(it.env, isEmpty);
      expect(it.customIcon, isFalse);
    });

    test('saves everything, and the detail shows it', () async {
      final picture = File('${home.path}/a.png')..writeAsBytesSync(png);
      await repository.editApp(
        'steam',
        key,
        AppChanges(
          title: 'Black Ops 2',
          args: const ['-x'],
          env: const {'A': '1'},
          icon: picture.path,
        ),
      );
      final it = await app();
      expect((it.title, it.ownTitle), ('Black Ops 2', 'setup'));
      expect(it.args, ['-x']);
      expect(it.editableArgs, ['-x']);
      expect(it.ownArgs, ['-own']);
      expect(it.env, {'A': '1'});
      expect(it.customIcon, isTrue);
      expect(File(it.iconPath!).readAsBytesSync(), png);
    });

    test('keeps the picture unless told to reset it', () async {
      final picture = File('${home.path}/a.png')..writeAsBytesSync(png);
      const changes = AppChanges(title: 'X', args: ['-own']);
      await repository.editApp(
        'steam',
        key,
        changes.copyWith(icon: picture.path),
      );
      await repository.editApp('steam', key, changes);
      expect((await app()).customIcon, isTrue);
      await repository.editApp('steam', key, changes.copyWith(resetIcon: true));
      expect((await app()).customIcon, isFalse);
      expect((await app()).title, 'X');
    });

    test('AE9 a refused picture saves nothing else', () async {
      final bad = File('${home.path}/a.txt')
        ..writeAsStringSync('not a picture at all');
      final result = await repository.editApp(
        'steam',
        key,
        AppChanges(title: 'X', icon: bad.path),
      );
      expect(result.getLeft().toNullable(), isA<BadPictureError>());
      expect((await app()).title, 'setup');
    });
  });
}
