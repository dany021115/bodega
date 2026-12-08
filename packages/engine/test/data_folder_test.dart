import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';

void main() {
  useMac();
  late String tmp;
  late Map<String, String> env;

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega')
        .resolveSymbolicLinksSync();
    env = {'HOME': '$tmp/user'};
  });
  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  String folder(String name) =>
      (Directory('$tmp/$name')..createSync(recursive: true)).path;

  group('data folder', () {
    test('choosing one and going back, moving nothing', () {
      final first = bodegaHome(env);
      Directory('$first/bottles/steam').createSync();
      final other = folder('disk/Bodega');

      chooseHome(env, other);
      expect(chosenHome(env), other);
      expect(bodegaHome(env), other);
      expect(Directory('$other/bottles/steam').existsSync(), isFalse);
      expect(Directory('$first/bottles/steam').existsSync(), isTrue);

      chooseHome(env, null);
      expect(chosenHome(env), isNull);
      expect(bodegaHome(env), first);
    });

    test('the default folder itself is no choice', () {
      final first = bodegaHome(env);
      chooseHome(env, folder('disk'));
      chooseHome(env, first);
      expect(chosenHome(env), isNull);
    });

    test('a folder that is already Bodega\'s is taken', () {
      final other = folder('old');
      Directory('$other/bottles/steam').createSync(recursive: true);
      Directory('$other/runtimes').createSync();
      chooseHome(env, other);
      expect(bodegaHome(env), other);
    });

    test('a folder with the user\'s files is refused', () {
      final theirs = folder('theirs');
      File('$theirs/Downloads/photo').createSync(recursive: true);
      expect(
        () => chooseHome(env, theirs),
        throwsA(
          isA<BadDataFolder>().having(
            (e) => e.problem,
            'problem',
            DataFolderProblem.notEmpty,
          ),
        ),
      );
      expect(chosenHome(env), isNull);
      expect(Directory('$theirs/bottles').existsSync(), isFalse);
    });

    test('a .DS_Store alone is still empty', () {
      final other = folder('finder');
      File('$other/.DS_Store').createSync();
      chooseHome(env, other);
      expect(chosenHome(env), other);
    });

    test('a missing folder is refused', () {
      expect(
        () => chooseHome(env, '$tmp/nope'),
        throwsA(isA<MissingFile>()),
      );
    });

    test('a chosen folder that is gone is an error, and stays gone', () {
      final other = folder('disk/Bodega');
      chooseHome(env, other);
      Directory('$tmp/disk').deleteSync(recursive: true);

      expect(
        () => bodegaHome(env),
        throwsA(isA<HomeUnavailable>().having((e) => e.path, 'path', other)),
      );
      expect(Directory('$tmp/disk').existsSync(), isFalse);

      // An empty mount point is not it either.
      Directory(other).createSync(recursive: true);
      expect(() => bodegaHome(env), throwsA(isA<HomeUnavailable>()));
      expect(Directory(other).listSync(), isEmpty);
    });

    test('BODEGA_HOME wins', () {
      chooseHome(env, folder('disk'));
      expect(
        bodegaHome({...env, 'BODEGA_HOME': '$tmp/mine'}),
        '$tmp/mine',
      );
    });
  });
}
