// AndroidRepositoryImpl against a local server and a real signature
// (android-support AN2): what is refused leaves nothing, and a cancelled
// download goes on where it stopped.
@TestOn('mac-os')
library;

import 'dart:async';
import 'dart:io';

import 'package:bodega/data/repository/android_repository_impl.dart';
import 'package:bodega/data/service/downloader.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:dio/dio.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

void main() {
  late Directory tmp;
  late HttpServer server;
  late AndroidRepositoryImpl repository;
  late List<int> zip;
  late String sums;
  var signer = 'release';
  final asked = <String>[];
  final image = List.filled(400000, 7);
  // Holds the image back after its first half.
  Completer<void>? hold;

  Future<String> run(String tool, List<String> args) async {
    final result = await Process.run(tool, args, workingDirectory: tmp.path);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return '${result.stdout}';
  }

  setUp(() async {
    tmp = Directory('/tmp').createTempSync('bda');
    asked.clear();
    signer = 'release';
    hold = null;
    final openssl = engine.hostPlatform.opensslTool!;
    for (final name in ['release', 'other']) {
      await run(openssl, [
        'genpkey', '-algorithm', 'EC', '-pkeyopt', 'ec_paramgen_curve:P-256', //
        '-out', '$name.pem',
      ]);
    }
    await run(openssl, [
      'pkey', '-in', 'release.pem', '-pubout', '-out', 'release.pub', //
    ]);
    // An engine that is an app, signed ad hoc like ours.
    final app = '${tmp.path}/x/Bodega Android.app/Contents';
    Directory('$app/MacOS').createSync(recursive: true);
    File('../../android/Info.plist').copySync('$app/Info.plist');
    File('/usr/bin/true').copySync('$app/MacOS/BodegaAndroid');
    await run('/usr/bin/codesign', [
      '--force', '--sign', '-', '${tmp.path}/x/Bodega Android.app', //
    ]);
    await run('/usr/bin/ditto', ['-c', '-k', 'x', 'e.zip']);
    zip = File('${tmp.path}/e.zip').readAsBytesSync();
    final name = engine.androidEngine.file;
    sums = '${await engine.sha256Of('${tmp.path}/e.zip')}  $name\n';

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.pathSegments.last;
      final range = request.headers.value('range');
      asked.add(range == null ? path : '$path $range');
      final response = request.response;
      if (path == name) {
        response.add(zip);
      } else if (path == 'SHA256SUMS-android') {
        response.write(sums);
      } else if (path == 'SHA256SUMS-android.sig') {
        File('${tmp.path}/sums').writeAsStringSync(sums);
        await run(openssl, [
          'dgst', '-sha256', '-sign', '$signer.pem', '-out', 'sig', 'sums', //
        ]);
        response.add(File('${tmp.path}/sig').readAsBytesSync());
      } else if (path == 'image') {
        final from = range == null
            ? 0
            : int.parse(RegExp(r'\d+').firstMatch(range)!.group(0)!);
        if (range != null) {
          response
            ..statusCode = 206
            ..headers.set(
              'content-range',
              'bytes $from-${image.length - 1}/${image.length}',
            );
        }
        response.contentLength = image.length - from;
        if (hold case final hold? when from == 0) {
          response.add(image.sublist(0, 200000));
          await response.flush();
          await hold.future;
          // The client left.
          await response.close().catchError((_) => null);
          return;
        }
        response.add(image.sublist(from));
      }
      await response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    repository =
        AndroidRepositoryImpl(
            TestHome('${tmp.path}/h'),
            Dio(),
            Downloader(Dio())..httpsOnly = false,
          )
          ..release = base
          ..publicKey = File('${tmp.path}/release.pub').readAsStringSync()
          ..imageUrl = (_) async => '$base/image';
    Directory('${tmp.path}/h').createSync();
  });

  tearDown(() async {
    await server.close(force: true);
    tmp.deleteSync(recursive: true);
  });

  Future<AppError?> install([List<AndroidStep>? steps]) async =>
      (await repository.install((step, _) {
        if (steps != null && (steps.isEmpty || steps.last != step)) {
          steps.add(step);
        }
      })).getLeft().toNullable();

  test('sums that Bodega did not sign: nothing is downloaded', () async {
    signer = 'other';
    expect(await install(), isA<UpdateBadSignatureError>());
    expect(asked, ['SHA256SUMS-android', 'SHA256SUMS-android.sig']);
    final status = (await repository.status()).toNullable()!;
    expect((status.engine, status.installed), (null, false));
  });

  test('an engine that is not the one signed is deleted', () async {
    zip = [...zip, 0];
    expect(await install(), isA<ChecksumMismatchError>());
    expect(Directory('${tmp.path}/h/android/downloads').listSync(), isEmpty);
    expect(Directory('${tmp.path}/h/android/engine').existsSync(), isFalse);
  });

  test('the engine stays when the image is wrong, and a wrong image goes; a '
      'cancelled one goes on where it stopped', () async {
    hold = Completer<void>();
    final steps = <AndroidStep>[];
    final running = install(steps);
    final part = File(
      '${tmp.path}/h/android/downloads/${engine.androidImage.file}.part',
    );
    for (var i = 0; i < 200; i++) {
      if (part.existsSync() && part.lengthSync() == 200000) break;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    repository.cancel();
    expect(await running, const AppError.cancelled());
    hold!.complete();
    expect(part.lengthSync(), 200000);
    expect(steps, [
      AndroidStep.downloadingEngine,
      AndroidStep.installingEngine,
      AndroidStep.downloadingAndroid,
    ]);
    final status = (await repository.status()).toNullable()!;
    expect(status.engine, engine.androidEngine.version);

    asked.clear();
    // Not the pinned image: refused once whole.
    expect(await install(), isA<ChecksumMismatchError>());
    expect(asked, ['image bytes=200000-']);
    expect(Directory('${tmp.path}/h/android/downloads').listSync(), isEmpty);
  });
}
