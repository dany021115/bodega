import 'dart:io';

import 'package:bodega/data/repository/bottle_repository_impl.dart';
import 'package:bodega/data/repository/game_repository_impl.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

/// A bottle `b` whose drive holds Steam with Half-Life 2 (Steam app 220,
/// whose fix is an offered opt-in) and the user's own `mine.exe`.
void _bottle(String home) {
  final drive = '$home/bottles/b/prefix/drive_c';
  final steam = '$drive/Program Files (x86)/Steam';
  File('$steam/steam.exe').createSync(recursive: true);
  File('$steam/steamapps/appmanifest_220.acf')
    ..createSync(recursive: true)
    ..writeAsStringSync('"appid" "220"\n"name" "HL2"\n"StateFlags" "4"');
  File('$drive/Games/mine.exe').createSync(recursive: true);
}

void main() {
  late Directory tmp;
  late String home;
  late BottleRepositoryImpl bottles;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bodega-editable');
    home = engine.bodegaHome({'BODEGA_HOME': '${tmp.path}/home'});
    _bottle(home);
    bottles = BottleRepositoryImpl(TestHome(home));
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  Future<BottleDetail> detail() async =>
      (await bottles.detail('b')).getOrElse((error) => fail('$error'));

  test('EA1 the bottle\'s variables are saved and read back', () async {
    expect((await detail()).env, isEmpty);
    await bottles.setOptions('b', env: {'A': '1'});
    expect((await detail()).env, {'A': '1'});
    await bottles.setOptions('b', env: {});
    expect((await detail()).env, isEmpty);
  });

  test('EA2 a program\'s backend is set, changed and removed', () async {
    // DXMT is a Mac backend: on a Linux host (CI) it is not a choice.
    engine.hostPlatform = const engine.MacPlatform();
    addTearDown(() => engine.hostPlatform = engine.HostPlatform.detect());
    engine.addApp(
      home,
      'b',
      'Mine',
      '$home/bottles/b/prefix/drive_c/Games/mine.exe',
    );
    final key = (await detail()).apps.firstWhere((a) => a.title == 'Mine').key;
    expect(
      (await detail()).apps.firstWhere((a) => a.key == key).backend,
      isNull,
    );

    await bottles.editApp(
      'b',
      key,
      const AppChanges(title: 'Mine', backend: 'dxmt'),
    );
    var now = await detail();
    expect(
      now.exceptions,
      contains(const ProgramBackend(exe: 'mine.exe', backend: 'dxmt')),
    );
    expect(now.apps.firstWhere((a) => a.key == key).backend, 'dxmt');
    expect(
      now.apps.firstWhere((a) => a.key == key).backendChoices,
      contains('wine'),
    );

    // Saving without a backend leaves it as it is.
    await bottles.editApp('b', key, const AppChanges(title: 'Mine'));
    expect(
      (await detail()).apps.firstWhere((a) => a.key == key).backend,
      'dxmt',
    );

    await bottles.editApp(
      'b',
      key,
      const AppChanges(title: 'Mine', backend: 'auto'),
    );
    now = await detail();
    expect(now.exceptions.where((e) => e.exe == 'mine.exe'), isEmpty);
  });

  test('EA5 a removed Steam game is listed and restored', () async {
    expect((await detail()).apps.map((a) => a.key), contains('steam:220'));
    await bottles.hideApp('b', 'steam:220');
    var now = await detail();
    expect(now.apps.map((a) => a.key), isNot(contains('steam:220')));
    expect(now.hiddenApps, const [HiddenApp(key: 'steam:220', title: 'HL2')]);
    await bottles.showApp('b', 'steam:220');
    now = await detail();
    expect(now.apps.map((a) => a.key), contains('steam:220'));
    expect(now.hiddenApps, isEmpty);
  });

  test('EA4 the optional fix is offered and taken', () async {
    final games = GameRepositoryImpl(TestHome(home));
    final before = (await games.appGames('b')).getOrElse((e) => fail('$e'));
    final hl2 = before.firstWhere((g) => g.key == 'steam:220');
    expect(hl2.config?.optInOffered, isTrue);
    expect(hl2.optInOn, isFalse);
    expect((await games.setOptIn('b', 'steam:220', true)).isRight(), isTrue);
    final after = (await games.appGames('b')).getOrElse((e) => fail('$e'));
    expect(after.firstWhere((g) => g.key == 'steam:220').optInOn, isTrue);
    expect(engine.bottleSettings(home, 'b').optIn, {'steam:220'});
  });
}
