import 'dart:convert';
import 'dart:io';

import 'package:bodega/data/repository/update_repository_impl.dart';
import 'package:bodega/data/service/downloader.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/app_update.dart';
import 'package:dio/dio.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  late Directory tmp;
  late HttpServer server;
  late String base;
  late UpdateRepositoryImpl repository;
  var tag = 'v1.4.0';
  var requests = 0;
  var dmg = utf8.encode('new dmg');
  var sums = '';
  var linuxSums = '';
  var deb = utf8.encode('new deb');
  var arch = utf8.encode('new arch');
  // SU2: whether the release has a signature, and the key that signs it.
  var signed = true;
  var signer = 'release';
  var installerFetched = 0;
  // A signature served as it is, made before the sums changed.
  List<int>? fixedSignature;
  late String opensslTool;

  /// [args] to the host's openssl, in [tmp]; it must succeed.
  List<int> openssl(List<String> args) {
    final result = Process.runSync(
      opensslTool,
      args,
      workingDirectory: tmp.path,
      stdoutEncoding: null,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return result.stdout as List<int>;
  }

  // The host's own tool, as the app's check: Arch has no /usr/bin/shasum.
  String sha(List<int> bytes) {
    final (tool, args) = engine.hostPlatform.sha256Tool;
    return Process.runSync(tool, [
      ...args,
      _write('${tmp.path}/sha', bytes),
    ]).stdout.toString().split(' ').first;
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bodega-update');
    tag = 'v1.4.0';
    requests = 0;
    linuxSums = '';
    deb = utf8.encode('new deb');
    arch = utf8.encode('new arch');
    signed = true;
    signer = 'release';
    installerFetched = 0;
    fixedSignature = null;
    // Kept here: a test takes openssl away from the app, not from the server.
    opensslTool = engine.hostPlatform.opensslTool!;
    for (final key in ['release', 'other']) {
      openssl([
        'ecparam',
        '-name',
        'prime256v1',
        '-genkey',
        '-noout',
        '-out',
        '$key.pem',
      ]);
    }
    openssl(['ec', '-in', 'release.pem', '-pubout', '-out', 'release.pub']);
    dmg = utf8.encode('new dmg');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    sums = '${sha(dmg)}  Bodega-1.4.0-macos-arm64.dmg\n';
    server.listen((request) {
      final response = request.response;
      switch (request.uri.path) {
        case '/releases':
          requests++;
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode([
              // The engine's and the libraries' releases share the list, and
              // one may be newer, or even marked Latest by mistake.
              {
                'tag_name': 'engine-wine-11.0-20991231T000000Z-release',
                'body': 'Wine',
                'html_url': '$base/engine',
                'assets': <Object?>[],
              },
              {
                'tag_name': 'v9.9.9',
                'draft': true,
                'body': 'A draft',
                'html_url': '$base/draft',
                'assets': <Object?>[],
              },
              {
                'tag_name': tag,
                'body': 'Release notes',
                'html_url': '$base/page',
                'assets': [
                  {
                    'name': 'Bodega-1.4.0-macos-arm64.dmg',
                    'browser_download_url':
                        '$base/download/Bodega-1.4.0-macos-arm64.dmg',
                  },
                  {
                    'name': 'SHA256SUMS-macos',
                    'browser_download_url': '$base/download/SHA256SUMS-macos',
                  },
                  if (signed)
                    {
                      'name': 'SHA256SUMS-macos.sig',
                      'browser_download_url':
                          '$base/download/SHA256SUMS-macos.sig',
                    },
                  for (final name in [
                    'Bodega-1.4.0-windows-setup.exe',
                    'SHA256SUMS-windows',
                    'SHA256SUMS-windows.sig',
                  ])
                    {
                      'name': name,
                      'browser_download_url': '$base/download/$name',
                    },
                  for (final name in [
                    'Bodega-1.4.0-linux-amd64.deb',
                    'Bodega-1.4.0-arch-x86_64.pkg.tar.zst',
                    'SHA256SUMS-linux',
                    'SHA256SUMS-linux.sig',
                  ])
                    {
                      'name': name,
                      'browser_download_url': '$base/download/$name',
                    },
                ],
              },
            ]),
          );
        case '/download/Bodega-1.4.0-macos-arm64.dmg':
          installerFetched++;
          response.add(dmg);
        case '/download/SHA256SUMS-macos':
          response.write(sums);
        case '/download/SHA256SUMS-macos.sig':
          // What the release workflow does to the sums the server gives now.
          File('${tmp.path}/sums').writeAsStringSync(sums);
          response.add(
            fixedSignature ??
                openssl(['dgst', '-sha256', '-sign', '$signer.pem', 'sums']),
          );
        case '/download/Bodega-1.4.0-linux-amd64.deb':
          response.add(deb);
        case '/download/Bodega-1.4.0-arch-x86_64.pkg.tar.zst':
          response.add(arch);
        case '/download/SHA256SUMS-linux':
          response.write(linuxSums);
        case '/download/SHA256SUMS-linux.sig':
          File('${tmp.path}/sums-linux').writeAsStringSync(linuxSums);
          response.add(
            openssl(['dgst', '-sha256', '-sign', '$signer.pem', 'sums-linux']),
          );
        default:
          response.statusCode = 404;
      }
      response.close();
    });

    PackageInfo.setMockInitialValues(
      appName: 'Bodega',
      packageName: 'com.dany021115.bodega',
      version: '1.3.0',
      buildNumber: '1',
      buildSignature: '',
    );
    repository =
        UpdateRepositoryImpl(Dio(), Downloader(Dio())..httpsOnly = false)
          ..releasesUrl = '$base/releases'
          ..os = 'macos'
          ..environment = const {}
          ..downloads = '${tmp.path}/downloads'
          ..publicKey = File('${tmp.path}/release.pub').readAsStringSync();
    repository
      ..linuxPackageKind = _noLinuxPackage
      ..pkexecAvailable = _noPkexec;
  });

  tearDown(() async {
    await server.close(force: true);
    tmp.deleteSync(recursive: true);
  });

  Future<AppUpdate?> check() async =>
      (await repository.check()).getOrElse((error) => fail('$error'));

  test('a newer release is an update for this Mac (A1, A2)', () async {
    final update = await check();
    expect(update?.version, '1.4.0');
    expect(update?.current, '1.3.0');
    expect(update?.notes, 'Release notes');
    expect(update?.installer, '$base/download/Bodega-1.4.0-macos-arm64.dmg');
    expect(update?.installable, isTrue);
  });

  test('the same or an older release is not, nor a bad tag (A1)', () async {
    for (final old in ['v1.3.0', 'v1.2.9', '1.3', 'latest']) {
      tag = old;
      expect(await check(), isNull, reason: old);
    }
  });

  test('every check asks, so a start right after another still sees the '
      'version; no answer is an error, which the start never shows (A1, '
      'issue #19)', () async {
    expect(await check(), isNotNull);
    expect((await check())?.version, '1.4.0');
    expect(requests, 2);
    repository.releasesUrl = '$base/missing';
    expect((await repository.check()).isLeft(), isTrue);
    await server.close(force: true);
    expect((await repository.check()).isLeft(), isTrue);
  });

  test('only a published vX.Y.Z release counts: not the engine\'s, nor a '
      'draft', () async {
    final update = await check();
    expect(update?.version, '1.4.0');
    expect(update?.page, '$base/page');
  });

  test('a Linux package only gets the command and the page (A2)', () async {
    repository.os = 'linux';
    final update = await check();
    expect(update?.installable, isFalse);
    expect(update?.command, contains('1.4.0'));
    expect(update?.page, '$base/page');
  });

  test('a .deb or Arch package updates from its release asset through '
      'pkexec and the package manager', () async {
    for (final pkg in [
      (
        kind: 'deb',
        asset: 'Bodega-1.4.0-linux-amd64.deb',
        bytes: deb,
        manager: '/usr/bin/apt-get',
        managerArgs: ['install', '-y'],
      ),
      (
        kind: 'arch',
        asset: 'Bodega-1.4.0-arch-x86_64.pkg.tar.zst',
        bytes: arch,
        manager: '/usr/bin/pacman',
        managerArgs: ['-U', '--noconfirm'],
      ),
    ]) {
      linuxSums = '${sha(pkg.bytes)}  ${pkg.asset}\n';
      String? ranCommand;
      List<String>? ranArgs;
      String? detachedCommand;
      List<String>? detachedArgs;
      repository
        ..os = 'linux'
        ..environment = const {}
        ..linuxPackageKind = (() => pkg.kind)
        ..pkexecAvailable = (() => true)
        ..runInstall = ((command, args) async {
          ranCommand = command;
          ranArgs = args;
          return ProcessResult(0, 0, '', '');
        })
        ..detach = ((command, args) async {
          detachedCommand = command;
          detachedArgs = args;
        });
      final update = await check();
      expect(update?.installer, '$base/download/${pkg.asset}');
      expect(update?.sums, '$base/download/SHA256SUMS-linux');
      expect(update?.signature, '$base/download/SHA256SUMS-linux.sig');
      expect(update?.installable, isTrue);
      expect(update?.command, isEmpty);
      final file = (await repository.download(
        update!,
        (_, _) {},
      )).getOrElse((error) => fail('$error'));
      expect(File(file!).readAsStringSync(), utf8.decode(pkg.bytes));
      final (command, args) = await repository.prepare(file);
      expect(command, 'pkexec');
      expect(args, [pkg.manager, ...pkg.managerArgs, file]);
      final installed = await repository.install(file);
      expect(installed.isRight(), isTrue);
      expect(ranCommand, 'pkexec');
      expect(ranArgs, [pkg.manager, ...pkg.managerArgs, file]);
      expect(File(file).existsSync(), isFalse);
      expect(detachedCommand, '/bin/sh');
      expect(detachedArgs, [
        '${tmp.path}/downloads/restart.sh',
        '$pid',
        '/opt/bodega/bodega',
      ]);
      final script = File(detachedArgs!.first);
      expect(script.readAsStringSync(), contains(r'exec "$2"'));
      final ran = await Process.run('/bin/sh', [
        script.path,
        '999999',
        '/bin/true',
      ]);
      expect(ran.exitCode, 0, reason: '${ran.stderr}');
    }
  });

  test('without pkexec, .deb and Arch keep their own manual command', () async {
    for (final entry in [
      (
        kind: 'deb',
        asset: 'Bodega-1.4.0-linux-amd64.deb',
        command: 'sudo apt install ./Bodega-1.4.0-linux-amd64.deb',
      ),
      (
        kind: 'arch',
        asset: 'Bodega-1.4.0-arch-x86_64.pkg.tar.zst',
        command: 'sudo pacman -U Bodega-1.4.0-arch-x86_64.pkg.tar.zst',
      ),
    ]) {
      repository
        ..os = 'linux'
        ..environment = const {}
        ..linuxPackageKind = (() => entry.kind)
        ..pkexecAvailable = (() => false);
      final update = await check();
      expect(update?.installer, isNull);
      expect(update?.installable, isFalse);
      expect(update?.command, entry.command);
      final file = _write('${tmp.path}/${entry.asset}', utf8.encode('package'));
      expect(
        (await repository.install(file)).getLeft().toNullable(),
        const AppError.updateNotInstallable(),
      );
    }
  });

  test(
    'a refused or failed package install keeps the app and the file',
    () async {
      repository
        ..os = 'linux'
        ..environment = const {}
        ..linuxPackageKind = (() => 'deb')
        ..pkexecAvailable = (() => true);
      final file = _write(
        '${tmp.path}/Bodega-1.4.0-linux-amd64.deb',
        utf8.encode('package'),
      );
      var detached = false;
      repository.detach = (command, args) async => detached = true;

      repository.runInstall = (command, args) async =>
          ProcessResult(0, 126, '', 'dismissed');
      final denied = await repository.install(file);
      expect(denied.getLeft().toNullable(), isA<UpdateAdminDeniedError>());
      expect(File(file).existsSync(), isTrue);
      expect(detached, isFalse);

      repository.runInstall = (command, args) async =>
          ProcessResult(0, 100, '', 'dpkg failed');
      final failed = await repository.install(file);
      final error = failed.getLeft().toNullable();
      expect(
        error,
        isA<ProcessFailedError>()
            .having((e) => e.exitCode, 'exitCode', 100)
            .having((e) => e.detail, 'detail', contains('dpkg failed')),
      );
      expect(File(file).existsSync(), isTrue);
      expect(detached, isFalse);
    },
  );

  test(
    'windows-rooms WR8: Windows gets the setup, which runs with /SILENT',
    () async {
      repository.os = 'windows';
      final update = await check();
      expect(
        update?.installer,
        '$base/download/Bodega-1.4.0-windows-setup.exe',
      );
      expect(update?.sums, '$base/download/SHA256SUMS-windows');
      expect(update?.signature, '$base/download/SHA256SUMS-windows.sig');
      final (command, args) = await repository.prepare(r'C:\Temp\setup.exe');
      expect(command, r'C:\Temp\setup.exe');
      expect(args, ['/SILENT']);
    },
  );

  test('the download must match its SHA-256 (A4)', () async {
    final update = (await check())!;
    final file = (await repository.download(
      update,
      (_, _) {},
    )).getOrElse((error) => fail('$error'));
    expect(File(file!).readAsStringSync(), 'new dmg');

    sums = '${'0' * 64}  Bodega-1.4.0-macos-arm64.dmg\n';
    File(file).deleteSync();
    final bad = await repository.download(update, (_, _) {});
    expect(
      bad.getLeft().toNullable(),
      const AppError.checksumMismatch('Bodega-1.4.0-macos-arm64.dmg'),
    );
    expect(File(file).existsSync(), isFalse);
  });

  test('SU3 the app carries the public key the release workflows check '
      'against', () {
    expect(
      releasePublicKey,
      File('../../packaging/release-key.pub').readAsStringSync(),
    );
    expect(releasePublicKey, startsWith('-----BEGIN PUBLIC KEY-----\n'));
  });

  group('SU2 the sums must be signed with the release key', () {
    Future<AppError?> refusal() async {
      final update = (await check())!;
      return (await repository.download(
        update,
        (_, _) {},
      )).getLeft().toNullable();
    }

    test('signed: the installer downloads', () async {
      expect(await refusal(), isNull);
      expect(installerFetched, 1);
    });

    test('no .sig in the release: refused before the installer', () async {
      signed = false;
      expect(
        await refusal(),
        const AppError.updateNoSignature('SHA256SUMS-macos.sig'),
      );
      expect(installerFetched, 0);
    });

    test('signed with another key: refused before the installer', () async {
      signer = 'other';
      expect(
        await refusal(),
        const AppError.updateBadSignature('SHA256SUMS-macos'),
      );
      expect(installerFetched, 0);
    });

    test('sums changed after signing: refused before the installer', () async {
      File('${tmp.path}/sums').writeAsStringSync(sums);
      fixedSignature = openssl([
        'dgst',
        '-sha256',
        '-sign',
        'release.pem',
        'sums',
      ]);
      sums = '${'1' * 64}  Bodega-1.4.0-macos-arm64.dmg\n';
      expect(
        await refusal(),
        const AppError.updateBadSignature('SHA256SUMS-macos'),
      );
      expect(installerFetched, 0);
    });

    test('no openssl: refused, and the page is the way', () async {
      final update = (await check())!;
      final saved = engine.hostPlatform;
      engine.hostPlatform = const _NoOpenssl();
      addTearDown(() => engine.hostPlatform = saved);
      final result = await repository.download(update, (_, _) {});
      expect(result.getLeft().toNullable(), const AppError.updateNoOpenssl());
      expect(installerFetched, 0);
    });
  });

  test('a release that lists no SHA-256 for its installer downloads nothing '
      '(A4)', () async {
    sums = '${sha(dmg)}  Bodega-1.4.0-linux-x86_64.AppImage\n';
    final update = (await check())!;
    final none = await repository.download(update, (_, _) {});
    expect(
      none.getLeft().toNullable(),
      const AppError.updateNoChecksum('Bodega-1.4.0-macos-arm64.dmg'),
    );
    expect(Directory(repository.downloads).existsSync(), isFalse);
  });

  test('what this copy cannot install by itself is not installable (A2, '
      'A4)', () async {
    repository.os = 'linux';
    final update = (await check())!;
    final download = await repository.download(update, (_, _) {});
    expect(
      download.getLeft().toNullable(),
      const AppError.updateNotInstallable(),
    );

    final image = _write('${tmp.path}/Bodega.dmg', utf8.encode('dmg'));
    Future<AppError?> install() async =>
        (await repository.install(image)).getLeft().toNullable();
    // Linux without an AppImage, then a Mac that does not run a .app.
    expect(await install(), const AppError.updateNotInstallable());
    repository
      ..os = 'macos'
      ..appPath = '${tmp.path}/bodega';
    expect(await install(), const AppError.updateNotInstallable());
  });

  test('a folder Bodega cannot write to is not writable (A4)', () async {
    final locked = Directory('${tmp.path}/Locked')..createSync();
    await Process.run('chmod', ['555', locked.path]);
    addTearDown(() => Process.run('chmod', ['755', locked.path]));
    repository.appPath = '${locked.path}/Bodega.app';
    final image = _write('${tmp.path}/Bodega.dmg', utf8.encode('dmg'));

    final install = await repository.install(image);
    expect(
      install.getLeft().toNullable(),
      AppError.updateNotWritable(locked.path),
    );
  });

  test('a file that is not a dmg is hdiutil failing, with what it said as '
      'the detail (E13)', () async {
    final apps = Directory('${tmp.path}/Apps')..createSync();
    repository.appPath = '${apps.path}/Bodega.app';
    final file = _write('${tmp.path}/Bodega.dmg', utf8.encode('not a dmg'));

    final install = await repository.install(file);
    expect(
      install.getLeft().toNullable(),
      isA<ProcessFailedError>()
          .having((e) => e.command, 'command', '/usr/bin/hdiutil')
          .having((e) => e.exitCode, 'exitCode', allOf(isNotNull, isNonZero))
          .having(
            (e) => e.detail,
            'detail',
            contains('hdiutil: attach failed'),
          ),
    );
    expect(apps.listSync(), isEmpty);
  }, skip: File('/usr/bin/hdiutil').existsSync() ? false : 'needs hdiutil');

  test('a failed attach leaves no mount folder behind (A5)', () async {
    final apps = Directory('${tmp.path}/Apps')..createSync();
    repository.appPath = '${apps.path}/Bodega.app';
    final file = _write('${tmp.path}/Bodega.dmg', utf8.encode('not a dmg'));
    // The system's temp folder, where the mount folder is made: one of this
    // test's own, which nothing else running writes to.
    final temp = Directory('${tmp.path}/temp')..createSync();

    final install = await IOOverrides.runZoned(
      () => repository.install(file),
      getSystemTempDirectory: () => temp,
    );
    expect(install.getLeft().toNullable(), isA<ProcessFailedError>());
    expect(temp.listSync(), isEmpty);
  }, skip: File('/usr/bin/hdiutil').existsSync() ? false : 'needs hdiutil');

  test('a dmg without the app is incomplete (A4)', () async {
    final apps = Directory('${tmp.path}/Apps')..createSync();
    repository.appPath = '${apps.path}/Bodega.app';
    _write('${tmp.path}/other/README', utf8.encode('no app here'));
    final image = '${tmp.path}/Bodega.dmg';
    final created = await Process.run('/usr/bin/hdiutil', [
      'create',
      '-quiet',
      '-srcfolder',
      '${tmp.path}/other',
      '-ov',
      image,
    ]);
    expect(created.exitCode, 0, reason: '${created.stderr}');

    final install = await repository.install(image);
    expect(
      install.getLeft().toNullable(),
      AppError.incompleteArchive(image, 'Bodega.app'),
    );
    expect(apps.listSync(), isEmpty);
  }, skip: File('/usr/bin/hdiutil').existsSync() ? false : 'needs hdiutil');

  test('macOS: the new app waits beside the old one, and the swap keeps the '
      'data (A4, A5)', () async {
    final apps = Directory('${tmp.path}/Apps')..createSync();
    final app = '${apps.path}/Bodega.app';
    _write('$app/Contents/Info.plist', utf8.encode('old'));
    _write(
      '${tmp.path}/new/Bodega.app/Contents/Info.plist',
      utf8.encode('new'),
    );
    final data = _write('${tmp.path}/data/bottle.json', utf8.encode('{}'));
    final image = '${tmp.path}/Bodega.dmg';
    await Process.run('/usr/bin/hdiutil', [
      'create',
      '-quiet',
      '-srcfolder',
      '${tmp.path}/new',
      '-ov',
      image,
    ]);
    repository.appPath = app;

    final (command, args) = await repository.prepare(image);
    expect(command, '/bin/sh');
    expect(
      apps
          .listSync()
          .map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty))
          .toList()
        ..sort(),
      ['.Bodega-update.app', 'Bodega.app'],
    );
    expect(File(image).existsSync(), isFalse);
    expect(
      '${(await Process.run('/usr/bin/hdiutil', ['info'])).stdout}',
      isNot(contains('bodega-update')),
    );

    // The swap, with a fake `open` and a process that already ended.
    final bin = Directory('${tmp.path}/bin')..createSync();
    _write(
      '${bin.path}/open',
      utf8.encode('#!/bin/sh\necho "\$@" > "${tmp.path}/opened"\n'),
    );
    await Process.run('chmod', ['755', '${bin.path}/open']);
    final swap = await Process.run(
      command,
      [args[0], '999999', args[2], args[3]],
      environment: {'PATH': '${bin.path}:/usr/bin:/bin'},
    );
    expect(swap.exitCode, 0, reason: '${swap.stderr}');
    expect(File('$app/Contents/Info.plist').readAsStringSync(), 'new');
    expect(Directory('$app.old').existsSync(), isFalse);
    expect(Directory('${apps.path}/.Bodega-update.app').existsSync(), isFalse);
    expect(File('${tmp.path}/opened').readAsStringSync().trim(), app);
    expect(File(data).readAsStringSync(), '{}');
  }, skip: File('/usr/bin/hdiutil').existsSync() ? false : 'needs hdiutil');

  test('an AppImage takes the place of the running one (A4)', () async {
    final appImage = _write('${tmp.path}/Bodega.AppImage', utf8.encode('old'));
    final download = _write('${tmp.path}/new.AppImage', utf8.encode('new'));
    repository
      ..os = 'linux'
      ..environment = {'APPIMAGE': appImage};

    final (command, args) = await repository.prepare(download);
    expect(command, appImage);
    expect(args, isEmpty);
    expect(File(appImage).readAsStringSync(), 'new');
    expect(File(appImage).statSync().mode & 0x40, isNonZero);
    expect(File(download).existsSync(), isFalse);
  });
}

String _write(String path, List<int> bytes) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  return path;
}

class _NoOpenssl extends engine.MacPlatform {
  const _NoOpenssl();

  @override
  String? get opensslTool => null;
}

String? _noLinuxPackage() => null;

bool _noPkexec() => false;
