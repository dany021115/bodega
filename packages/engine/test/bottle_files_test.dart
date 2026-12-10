import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';

void main() {
  useMac();
  late String tmp, home, drive, mac;

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-files')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
    drive = '$home/bottles/b/prefix/drive_c';
    Directory(drive).createSync(recursive: true);
    // Stands for the Mac's own folders, where a bottle's links lead: a
    // program in it must never show up as the bottle's.
    mac = '$tmp/mac';
    File('$mac/Sub/outside.exe').createSync(recursive: true);
    File('$mac/outside.exe').createSync(recursive: true);
  });

  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  File touch(String relative) =>
      File('$drive/$relative')..createSync(recursive: true);

  void folder(String relative) =>
      Directory('$drive/$relative').createSync(recursive: true);

  /// A link inside the bottle to the Mac's folder, as Wine makes them.
  void link(String relative) {
    Directory('$drive/$relative').parent.createSync(recursive: true);
    Link('$drive/$relative').createSync(mac);
  }

  List<String> names(BottleFolder folder) => [
    for (final entry in folder.entries) '${entry.kind.name} ${entry.name}',
  ];

  group('bottleFolder (BF1, BF2)', () {
    test('folders and links first, then programs, each by name; no other '
        'files', () {
      folder('Zeta');
      folder('alpha');
      link('Mine');
      touch('b.exe');
      touch('A.EXE');
      touch('c.Exe');
      touch('notes.txt');
      touch('lib.dll');

      final root = bottleFolder(home, 'b');

      expect(root.windowsPath, r'C:\');
      expect(names(root), [
        'folder alpha',
        'link Mine',
        'folder Zeta',
        'exe A.EXE',
        'exe b.exe',
        'exe c.Exe',
      ]);
    });

    test('each entry has its unix path and its Windows path', () {
      touch('Program Files/Game/game.exe');

      final entry = bottleFolder(
        home,
        'b',
        r'C:\Program Files\Game',
      ).entries.single;

      expect(entry.path, '$drive/Program Files/Game/game.exe');
      expect(entry.windowsPath, r'C:\Program Files\Game\game.exe');
    });

    test('the path ignores case and slashes, and comes back as the disk '
        'spells it', () {
      touch('Program Files/Game/game.exe');

      final found = bottleFolder(home, 'b', 'c:/PROGRAM FILES/game/');

      expect(found.windowsPath, r'C:\Program Files\Game');
      expect(
        found.entries.single.windowsPath,
        r'C:\Program Files\Game\game.exe',
      );
    });

    test(r'C:, c:/, C:\ and nothing are all the root', () {
      touch('root.exe');
      for (final path in ['C:', 'c:/', r'C:\', '', r'C:\.\']) {
        final root = bottleFolder(home, 'b', path);
        expect(root.windowsPath, r'C:\', reason: path);
        expect(names(root), ['exe root.exe'], reason: path);
      }
    });

    test('a link is listed, never opened: what it leads to is not shown', () {
      link('users/q/Documents');

      final user = bottleFolder(home, 'b', r'C:\users\q');

      expect(names(user), ['link Documents']);
      expect(
        () => bottleFolder(home, 'b', r'C:\users\q\Documents'),
        throwsA(
          isA<UnexpectedLink>().having(
            (f) => f.path,
            'path',
            r'C:\users\q\Documents',
          ),
        ),
      );
    });

    test('no step of the path goes through a link, not even in the middle', () {
      link('users/q/Desktop/My Mac Desktop');
      link('users/Default/Desktop');

      for (final path in [
        r'C:\users\q\Desktop\My Mac Desktop\Sub',
        r'C:\users\Default\Desktop\Sub',
        r'C:\USERS\default\desktop\sub',
      ]) {
        expect(
          () => bottleFolder(home, 'b', path),
          throwsA(isA<UnexpectedLink>()),
          reason: path,
        );
      }
    });

    test('a path outside C: is no folder of the bottle', () {
      Directory('$home/bottles/b/prefix/dosdevices').createSync();
      Link('$home/bottles/b/prefix/dosdevices/z:').createSync('/');
      touch('Program Files/a.exe');

      for (final path in [
        r'C:\..',
        r'C:\..\dosdevices',
        r'C:\Program Files\..\..\dosdevices\z:',
        r'Z:\',
        r'D:\Games',
        r'\\server\share',
        r'Program Files',
        '/etc',
      ]) {
        expect(
          () => bottleFolder(home, 'b', path),
          throwsA(isA<MissingFile>()),
          reason: path,
        );
      }
    });

    test('dosdevices is never listed', () {
      Directory('$home/bottles/b/prefix/dosdevices').createSync();
      Link('$home/bottles/b/prefix/dosdevices/z:').createSync('/');
      folder('windows');

      expect(names(bottleFolder(home, 'b')), ['folder windows']);
    });

    test('a folder that is not there, or a file, is MissingFile', () {
      touch('a.exe');
      for (final path in [r'C:\Nope', r'C:\a.exe']) {
        expect(
          () => bottleFolder(home, 'b', path),
          throwsA(isA<MissingFile>().having((f) => f.path, 'path', path)),
        );
      }
    });

    test('a bottle without its C: drive is not ready, a missing one not '
        'found', () {
      Directory('$home/bottles/new').createSync();

      expect(() => bottleFolder(home, 'new'), throwsA(isA<BottleNotReady>()));
      expect(() => bottleFolder(home, 'none'), throwsA(isA<BottleNotFound>()));
    });
  });

  group('findBottleExes (BF4)', () {
    List<String> found(BottleFileSearch search) => [
      for (final file in search.files) file.windowsPath,
    ];

    test('finds programs whose name holds the text, ignoring case, in every '
        'folder below', () {
      touch('Program Files/Game/Game.exe');
      touch('Program Files/Game/bin/GAMESERVER.EXE');
      touch('Program Files/Game/readme-game.txt');
      touch('Program Files/Other/other.exe');

      final search = findBottleExes(home, 'b', 'game');

      expect(found(search), [
        r'C:\Program Files\Game\Game.exe',
        r'C:\Program Files\Game\bin\GAMESERVER.EXE',
      ]);
      expect(search.capped, isFalse);
      expect(search.files.first.path, '$drive/Program Files/Game/Game.exe');
    });

    test('the nearest come first', () {
      // Neither way of going depth first gives this order.
      touch('A/Deep/Deeper/game.exe');
      touch('M/game.exe');
      touch('Z/Deep/Deeper/game.exe');

      expect(found(findBottleExes(home, 'b', 'game')), [
        r'C:\M\game.exe',
        r'C:\A\Deep\Deeper\game.exe',
        r'C:\Z\Deep\Deeper\game.exe',
      ]);
    });

    test('searches only below the folder it starts from', () {
      touch('Program Files/A/a.exe');
      touch('Program Files (x86)/B/a.exe');

      expect(
        found(findBottleExes(home, 'b', 'a', windowsPath: r'c:\program files')),
        [r'C:\Program Files\A\a.exe'],
      );
    });

    test('never goes through a link', () {
      link('users/q/Documents');
      link('users/q/Desktop/My Mac Desktop');

      expect(found(findBottleExes(home, 'b', 'outside')), isEmpty);
    });

    test(
      r'from C:\ it leaves C:\windows out; from inside it, it searches it',
      () {
        touch('windows/system32/notepad.exe');
        touch('Program Files/notepad++/notepad++.exe');

        expect(found(findBottleExes(home, 'b', 'notepad')), [
          r'C:\Program Files\notepad++\notepad++.exe',
        ]);
        expect(
          found(
            findBottleExes(home, 'b', 'notepad', windowsPath: r'C:\Windows'),
          ),
          [r'C:\windows\system32\notepad.exe'],
        );
        // Only C:\windows: a folder of that name deeper down is searched.
        touch('Program Files/App/windows/app.exe');
        expect(found(findBottleExes(home, 'b', 'app.exe')), [
          r'C:\Program Files\App\windows\app.exe',
        ]);
      },
    );

    test('stops at the limit, and says so only when there were more', () {
      for (var i = 0; i < bottleFilesLimit; i++) {
        touch('Many/p${i.toString().padLeft(3, '0')}.exe');
      }

      final exact = findBottleExes(home, 'b', 'p');
      expect(exact.files, hasLength(bottleFilesLimit));
      expect(exact.capped, isFalse);

      touch('Many/p999.exe');
      final more = findBottleExes(home, 'b', 'p');
      expect(more.files, hasLength(bottleFilesLimit));
      expect(more.capped, isTrue);
      expect(more.files.last.name, 'p199.exe');
    });

    test('a path outside C: is refused as in a listing', () {
      expect(
        () => findBottleExes(home, 'b', 'a', windowsPath: r'C:\..'),
        throwsA(isA<MissingFile>()),
      );
      link('users/q/Documents');
      expect(
        () => findBottleExes(
          home,
          'b',
          'a',
          windowsPath: r'C:\users\q\Documents\Sub',
        ),
        throwsA(isA<UnexpectedLink>()),
      );
    });
  });

  group('bodega files (BF5)', () {
    Future<(int, String)> run(List<String> args) async {
      final out = StringBuffer();
      final verb = filesVerb(args, out);
      expect(verb, isNotNull, reason: '$args');
      return (await verb!(home), '$out');
    }

    test('lists a folder, the root by default', () async {
      folder('Program Files');
      touch('Program Files/Game/game.exe');
      link('Mine');

      expect(await run(['b']), (
        0,
        'C:\\\n  link    Mine\n  folder  Program Files\n',
      ));
      expect(await run(['b', r'c:\program files\game']), (
        0,
        'C:\\Program Files\\Game\n  exe     game.exe\n',
      ));
    });

    test('finds programs, from the root or from a folder', () async {
      touch('Program Files/Game/game.exe');
      touch('Other/game.exe');

      expect(await run(['b', '--find', 'GAME']), (
        0,
        'C:\\Other\\game.exe\nC:\\Program Files\\Game\\game.exe\n',
      ));
      expect(await run(['b', '--find', 'game', r'C:\Program Files']), (
        0,
        'C:\\Program Files\\Game\\game.exe\n',
      ));
    });

    test('says when it shows only the first ones', () async {
      for (var i = 0; i <= bottleFilesLimit; i++) {
        touch('Many/p$i.exe');
      }

      final (code, out) = await run(['b', '--find', 'p']);

      expect(code, 0);
      expect(out.trim().split('\n'), hasLength(bottleFilesLimit + 1));
      expect(out, contains('only the first $bottleFilesLimit are shown'));
    });

    test('a bad usage is null', () {
      for (final args in [
        <String>[],
        ['b', '--find'],
        ['b', '--nope'],
        ['--find', 'x'],
        ['b', r'C:\', 'extra'],
      ]) {
        expect(filesVerb(args, StringBuffer()), isNull, reason: '$args');
      }
    });

    test('the usage lists it', () {
      expect(bodegaUsage, contains('bodega files <bottle> [windows-path]'));
      expect(
        bodegaUsage,
        contains('bodega files <bottle> --find <text> [windows-path]'),
      );
    });
  });
}
