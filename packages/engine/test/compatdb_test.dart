import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'runtimes_test.dart' show fakeMach9Runtime, mach9Bottle;

/// The golden strings of design §4.2 and `graphics.md` MG4–MG9.
void main() {
  useMac();
  late String tmp, home;
  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
    fakeMach9Runtime(home);
  });
  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  const menu = 'dll_overrides=winemenubuilder.exe=';

  group('MG5 design §4.2', () {
    test('bottle wine', () {
      mach9Bottle(home, 'b', '{"backend": "wine"}');
      expect(
        compatdbRules(home, 'b', 'game.exe'),
        'exe=*;dxgi=wined3d;d3d9=wined3d;$menu',
      );
    });

    test(
      'bottle auto, exception iw5mp.exe=wine, plutonium.exe with the HUD',
      () {
        mach9Bottle(
          home,
          'b',
          '{"programs": {"iw5mp.exe": {"backend": "wine"}}}',
        );
        expect(
          compatdbRules(home, 'b', 'plutonium.exe', hud: true),
          'exe=*;metal_hud=true;$menu\n'
          'exe=iw5mp.exe;dxgi=wined3d;d3d9=wined3d',
        );
      },
    );

    test('same bottle: run --backend mtld3d iw5mp.exe', () {
      mach9Bottle(
        home,
        'b',
        '{"programs": {"iw5mp.exe": {"backend": "wine"}}}',
      );
      expect(
        compatdbRules(home, 'b', 'iw5mp.exe', backend: 'mtld3d'),
        'exe=*;d3d9=mtld3d;$menu\n'
        'exe=iw5mp.exe;d3d9=mtld3d',
      );
    });

    test('mtld3d sets d3d8 too on a runtime that draws D3D8 (MG1)', () {
      mach9Bottle(
        home,
        'b',
        '{"programs": {"gta3.exe": {"backend": "mtld3d"}}}',
      );
      Directory('$home/runtimes/mach9-0.4.0/engine/lib/wine/d3d8/mtld3d')
          .createSync(recursive: true);
      expect(
        compatdbRules(home, 'b', 'iw5mp.exe', backend: 'mtld3d'),
        'exe=*;d3d9=mtld3d;d3d8=mtld3d;$menu\n'
        'exe=iw5mp.exe;d3d9=mtld3d;d3d8=mtld3d',
      );
      expect(
        compatdbRules(home, 'b', 'iw5mp.exe'),
        'exe=*;$menu\n'
        'exe=gta3.exe;d3d9=mtld3d;d3d8=mtld3d',
      );
      // wine leaves D3D8 unset, which is wined3d.
      expect(
        compatdbRules(home, 'b', 'iw5mp.exe', backend: 'wine'),
        'exe=*;dxgi=wined3d;d3d9=wined3d;$menu\n'
        'exe=iw5mp.exe;dxgi=wined3d;d3d9=wined3d',
      );
    });

    test('DLSS sets nvext on the program\'s own line from 0.8.0 (MG1)', () {
      mach9Bottle(home, 'b', '{"dlss": true}');
      mach9Bottle(home, 'c');
      // 0.4.0 has no DLSS, and its compatdb would warn about nvext.
      expect(mach9Dlss(home), isFalse);
      expect(compatdbRules(home, 'b', 'game.exe'), 'exe=*;$menu');
      Link('$home/runtimes/mach9').deleteSync();
      fakeMach9Runtime(home, version: '0.8.0');
      expect(mach9Dlss(home), isTrue);
      expect(
        compatdbRules(home, 'b', 'game.exe', backend: 'dxmt'),
        'exe=*;dxgi=dxmt;$menu\n'
        'exe=game.exe;dxgi=dxmt;nvext=true',
      );
      expect(compatdbRules(home, 'c', 'game.exe'), 'exe=*;$menu');
      // A Steam game gets it on its steam:<id> line; the client alone, never.
      expect(
        compatdbRules(home, 'b', r'C:\Steam\steam.exe', appKey: 'steam:220'),
        'exe=*;$menu\nexe=steam:220;nvext=true',
      );
      expect(compatdbRules(home, 'b', r'C:\Steam\steam.exe'), 'exe=*;$menu');
    });

    test('the launched program keeps its own exception', () {
      mach9Bottle(
        home,
        'b',
        '{"programs": {"iw5mp.exe": {"backend": "wine"}}}',
      );
      expect(
        compatdbRules(home, 'b', r'C:\Games\IW5MP.EXE'),
        'exe=*;dxgi=wined3d;d3d9=wined3d;$menu\n'
        'exe=iw5mp.exe;dxgi=wined3d;d3d9=wined3d',
      );
    });

    test('--backend auto on any bottle', () {
      mach9Bottle(
        home,
        'b',
        '{"backend": "dxmt", "programs": {"a.exe": {"backend": "wine"}}}',
      );
      expect(compatdbRules(home, 'b', 'a.exe', backend: 'auto'), 'exe=*;$menu');
      expect(
        compatdbRules(home, 'b', 'other.exe', backend: 'auto'),
        'exe=*;$menu',
      );
    });

    test('a bodega bottle has none', () {
      Directory('$home/bottles/x86').createSync(recursive: true);
      expect(compatdbRules(home, 'x86', 'game.exe'), isNull);
    });
  });

  group('MG5 combinations', () {
    const settings =
        '{"backend": "dxmt", "programs": {'
        '"b.exe": {"backend": "mtld3d"}, '
        '"a.exe": {"backend": "wine", "hud": true}, '
        '"c.exe": {"hud": true}, '
        '"d.exe": {"env": {"X": "1"}}}}';

    test('the bottle choice, other programs sorted, HUD lines kept', () {
      mach9Bottle(home, 'b', settings);
      expect(
        compatdbRules(home, 'b', 'game.exe'),
        'exe=*;dxgi=dxmt;$menu\n'
        'exe=a.exe;dxgi=wined3d;d3d9=wined3d;metal_hud=true\n'
        'exe=b.exe;d3d9=mtld3d\n'
        'exe=c.exe;metal_hud=true',
      );
    });

    test("a program's saved HUD goes on exe=*", () {
      mach9Bottle(home, 'b', settings);
      expect(
        compatdbRules(home, 'b', 'c.exe'),
        'exe=*;dxgi=dxmt;metal_hud=true;$menu\n'
        'exe=a.exe;dxgi=wined3d;d3d9=wined3d;metal_hud=true\n'
        'exe=b.exe;d3d9=mtld3d',
      );
    });

    test('an option drops the other exceptions, not their HUD', () {
      mach9Bottle(home, 'b', settings);
      expect(
        compatdbRules(home, 'b', 'b.exe', backend: 'dxmt'),
        'exe=*;dxgi=dxmt;$menu\n'
        'exe=b.exe;dxgi=dxmt\n'
        'exe=a.exe;metal_hud=true\n'
        'exe=c.exe;metal_hud=true',
      );
    });

    test('an option of auto gives no program line', () {
      mach9Bottle(home, 'b', settings);
      expect(
        compatdbRules(home, 'b', 'b.exe', backend: 'auto', hud: true),
        'exe=*;metal_hud=true;$menu\n'
        'exe=a.exe;metal_hud=true\n'
        'exe=c.exe;metal_hud=true',
      );
    });
  });

  group('MG4 the writer', () {
    test('escapes %, ; and control bytes in exe keys', () {
      mach9Bottle(home, 'b');
      setBackend(home, 'b', 'wine', exe: 'a;b%c.exe');
      setBackend(home, 'b', 'mtld3d', exe: 'tab\there.exe');
      final rules = compatdbRules(home, 'b', 'a;b%c.exe')!;
      expect(rules.split('\n'), [
        'exe=*;dxgi=wined3d;d3d9=wined3d;$menu',
        'exe=a%3Bb%25c.exe;dxgi=wined3d;d3d9=wined3d',
        'exe=tab%09here.exe;d3d9=mtld3d',
      ]);
      expect(rules, isNot(endsWith('\n')));
    });
  });

  group('MG9 the user rules', () {
    test('a bottle variable is appended after a newline', () {
      mach9Bottle(
        home,
        'b',
        '{"env": {"WINE_COMPATDB": "exe=a.exe;d3d9=wined3d"}}',
      );
      expect(
        compatdbRules(home, 'b', 'game.exe'),
        'exe=*;$menu\nexe=a.exe;d3d9=wined3d',
      );
    });

    test("the program's variable beats the bottle's", () {
      mach9Bottle(
        home,
        'b',
        '{"env": {"WINE_COMPATDB": "exe=a.exe;d3d9=wined3d"}, '
            '"programs": {"g.exe": {"env": {"WINE_COMPATDB": "exe=g.exe;metal_hud=true"}}}}',
      );
      expect(
        compatdbRules(home, 'b', 'g.exe'),
        'exe=*;$menu\nexe=g.exe;metal_hud=true',
      );
    });
  });

  group('MG3 choices in rules', () {
    test('a Rosetta name is not for Mach9', () {
      mach9Bottle(home, 'b');
      for (final name in ['dxvk', 'dxvk9', 'd3dmetal']) {
        expect(
          () => compatdbRules(home, 'b', 'g.exe', backend: name),
          throwsA(
            isA<BackendNotForRuntime>()
                .having((f) => f.backend, 'backend', name)
                .having((f) => f.runtime, 'runtime', RuntimeKind.mach9),
          ),
          reason: name,
        );
      }
    });

    test('a name the runtime lacks is not installed', () {
      Link('$home/runtimes/mach9').deleteSync();
      fakeMach9Runtime(home, version: '0.5.0', skip: ['d3d9/mtld3d']);
      mach9Bottle(home, 'b');
      expect(
        () => compatdbRules(home, 'b', 'g.exe', backend: 'mtld3d'),
        throwsA(isA<BackendNotInstalled>()),
      );
    });
  });

  group('PE7 and PE8 the app\'s own line', () {
    const options =
        '{"native": {"games/game.exe": ["largeAddressAware", "noForceNx"]}}';

    test('the options go on the app\'s line, in Key::ALL order', () {
      mach9Bottle(home, 'b', options);
      expect(
        compatdbRules(home, 'b', 'game.exe', appKey: 'games/game.exe'),
        'exe=*;$menu\n'
        'exe=game.exe;large_address_aware=true;force_nx=false',
      );
    });

    test('with an exception they join its line', () {
      mach9Bottle(
        home,
        'b',
        '{"programs": {"game.exe": {"backend": "dxmt"}}, '
            '"native": {"games/game.exe": ["noForceNx", "largeAddressAware"]}}',
      );
      expect(
        compatdbRules(home, 'b', 'game.exe', appKey: 'games/game.exe'),
        'exe=*;dxgi=dxmt;$menu\n'
        'exe=game.exe;dxgi=dxmt;large_address_aware=true;force_nx=false',
      );
    });

    test('a Steam game gets steam:<id>, with the HUD there', () {
      mach9Bottle(home, 'b', '{"native": {"steam:220": ["cglOpenGl"]}}');
      expect(
        compatdbRules(
          home,
          'b',
          r'C:\Program Files (x86)\Steam\steam.exe',
          backend: 'wine',
          hud: true,
          appKey: 'steam:220',
        ),
        'exe=*;dxgi=wined3d;d3d9=wined3d;$menu\n'
        'exe=steam:220;dxgi=wined3d;d3d9=wined3d;opengl=cgl;metal_hud=true',
      );
    });

    test('FE1 the FEX options are env fields, last and exact', () {
      mach9Bottle(
        home,
        'b',
        '{"native": {"games/game.exe": '
            '["fullX87Precision", "largeAddressAware", "strictCodeTracking"], '
            '"steam:220": ["strictCodeTracking"]}}',
      );
      expect(
        compatdbRules(home, 'b', 'game.exe', appKey: 'games/game.exe'),
        'exe=*;$menu\n'
        'exe=game.exe;large_address_aware=true;'
        'env=FEX_X87REDUCEDPRECISION=0;env=FEX_SMCCHECKS=full',
      );
      expect(
        compatdbRules(
          home,
          'b',
          r'C:\Program Files (x86)\Steam\steam.exe',
          hud: true,
          appKey: 'steam:220',
        ),
        'exe=*;$menu\n'
        'exe=steam:220;metal_hud=true;env=FEX_SMCCHECKS=full',
      );
    });

    test('a program that is no Steam app keeps its lines', () {
      mach9Bottle(home, 'b');
      expect(
        compatdbRules(home, 'b', 'game.exe', backend: 'wine', hud: true),
        'exe=*;dxgi=wined3d;d3d9=wined3d;metal_hud=true;$menu\n'
        'exe=game.exe;dxgi=wined3d;d3d9=wined3d',
      );
    });

    test('setNativeOption keeps them sorted, and off removes the app', () {
      final dir = mach9Bottle(home, 'b');
      File('$dir/prefix/drive_c/games/game.exe').createSync(recursive: true);
      addApp(home, 'b', 'Game', 'games/game.exe');
      for (final option in [
        NativeOption.vulkanWined3d,
        NativeOption.cglOpenGl,
      ]) {
        setNativeOption(home, 'b', 'games/game.exe', option, on: true);
      }
      expect(bottleSettings(home, 'b').native, {
        'games/game.exe': ['cglOpenGl', 'vulkanWined3d'],
      });
      expect(nativeOptions(home, 'b', 'games/game.exe'), {
        NativeOption.cglOpenGl,
        NativeOption.vulkanWined3d,
      });
      for (final option in NativeOption.values) {
        setNativeOption(home, 'b', 'games/game.exe', option, on: false);
      }
      expect(
        File('$dir/settings.json').readAsStringSync(),
        isNot(contains('native')),
      );
      expect(
        () => setNativeOption(
          home,
          'b',
          'nope',
          NativeOption.cglOpenGl,
          on: true,
        ),
        throwsA(isA<AppNotFound>()),
      );
    });

    test('a Rosetta bottle sends no rules at all', () {
      final dir = '$home/bottles/x86';
      File('$dir/settings.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(options);
      expect(
        compatdbRules(home, 'x86', 'game.exe', appKey: 'games/game.exe'),
        isNull,
      );
    });
  });
}
