import 'dart:convert';
import 'dart:io';

import 'package:bodega/data/service/downloader.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/app_update.dart';
import 'package:bodega/domain/repository/update_repository.dart';
import 'package:dio/dio.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The repository is public, so the app reads its own releases. Up to 1.4.1
/// it read `bodega-releases`, which the release workflows still fill for them.
/// The list, not `/releases/latest`: the engine's and the libraries' releases
/// live here too, and one marked Latest by mistake would hide the app's.
const _releases =
    'https://api.github.com/repos/dany021115/bodega/releases?per_page=30';

/// Bodega's release key, the public half (SU3): the release workflows sign
/// each `SHA256SUMS-<os>` with its private half, and an update is installed
/// only when this checks that signature. The same text as
/// `packaging/release-key.pub`, which a test holds.
const releasePublicKey = '''
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEElG3GL/rfiDFiPxaNpjm0xq+kipJ
Qs70sdqM3IraTp/h+LmyhedQmqurQUtCpvVk+nCW5BG8mvHpO1udpbA65Q==
-----END PUBLIC KEY-----
''';

/// An app release's tag: `vX.Y.Z`, nothing else.
final _appTag = RegExp(r'^v\d+\.\d+\.\d+$');

/// Run by `sh` apart from the app: waits for Bodega to close, then puts the
/// new version in its place and opens it. If the move fails, the old version
/// goes back.
const _swap = r'''
while kill -0 "$1" 2>/dev/null; do sleep 0.5; done
if mv "$2" "$2.old" && mv "$3" "$2"; then
  rm -rf "$2.old"
elif [ -d "$2.old" ] && [ ! -e "$2" ]; then
  mv "$2.old" "$2"
fi
open "$2"
''';

@LazySingleton(as: UpdateRepository)
class UpdateRepositoryImpl implements UpdateRepository {
  final Dio _dio;
  final Downloader _downloader;
  CancelToken? _cancel;

  UpdateRepositoryImpl(this._dio, this._downloader);

  @visibleForTesting
  String releasesUrl = _releases;

  @visibleForTesting
  String os = Platform.operatingSystem;

  @visibleForTesting
  Map<String, String> environment = Platform.environment;

  /// What checks the sums' signature (SU2).
  @visibleForTesting
  String publicKey = releasePublicKey;

  /// The running `.app` on macOS.
  @visibleForTesting
  late String appPath = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .path;

  /// Outside the data folder, which an update never touches (A5).
  @visibleForTesting
  String downloads = '${Directory.systemTemp.path}/bodega-update';

  @override
  Future<Either<AppError, AppUpdate?>> check() => repositoryCall(() async {
    // Every start asks: "Not now" saves nothing, so a newer version shows
    // again at the next start until it is installed (issue #19). A failure is
    // an error now, for the settings' row; at start the bloc shows nothing
    // (A1).
    final releases = (await _dio.get<List<dynamic>>(releasesUrl)).data!;
    final release = _newestApp(releases);
    if (release == null) return null;
    final latest = _semver('${release['tag_name']}');
    final current = (await PackageInfo.fromPlatform()).version;
    final running = _semver(current);
    if (latest == null || running == null) return null;
    if (_compare(latest, running) <= 0) return null;
    final version = latest.join('.');

    final assets = {
      for (final asset in release['assets'] as List)
        (asset as Map)['name'] as String:
            asset['browser_download_url'] as String,
    };
    // A2: what this machine can install by itself.
    final (installer, sums) = switch (os) {
      'macos' => ('Bodega-$version-macos-arm64.dmg', 'SHA256SUMS-macos'),
      'windows' => (
        'Bodega-$version-windows-x86_64-setup.exe',
        'SHA256SUMS-windows',
      ),
      'linux' when environment.containsKey('APPIMAGE') => (
        'Bodega-$version-linux-x86_64.AppImage',
        'SHA256SUMS-linux',
      ),
      _ => (null, null),
    };
    return AppUpdate(
      version: version,
      current: current,
      notes: '${release['body'] ?? ''}'.trim(),
      page: '${release['html_url']}',
      installer: assets[installer],
      sums: assets[sums],
      signature: assets['$sums.sig'],
      command: installer != null
          ? ''
          : File('/usr/bin/pacman').existsSync()
          ? 'sudo pacman -U Bodega-$version-arch-x86_64.pkg.tar.zst'
          : 'sudo apt install ./Bodega-$version-linux-amd64.deb',
    );
  });

  /// The newest published app release of [releases]: a `vX.Y.Z` tag, neither
  /// a draft nor a prerelease.
  static Map<String, dynamic>? _newestApp(List<dynamic> releases) {
    Map<String, dynamic>? best;
    List<int>? bestVersion;
    for (final item in releases) {
      if (item is! Map<String, dynamic>) continue;
      final tag = '${item['tag_name']}';
      if (item['draft'] == true || item['prerelease'] == true) continue;
      if (!_appTag.hasMatch(tag)) continue;
      final version = _semver(tag);
      if (version == null) continue;
      if (bestVersion == null || _compare(version, bestVersion) > 0) {
        best = item;
        bestVersion = version;
      }
    }
    return best;
  }

  @override
  Future<Either<AppError, String?>> download(
    AppUpdate update,
    void Function(int received, int? total) onProgress,
  ) => repositoryCall(() async {
    final installer = update.installer, sums = update.sums;
    if (installer == null || sums == null) {
      throw const AppError.updateNotInstallable();
    }
    final name = Uri.parse(installer).pathSegments.last;
    final listing = await _signed(sums, update.signature);
    // `sha256sum` lines: `<hash>  <name>`, with `*` before binary names.
    final want = [
      for (final line in LineSplitter.split(listing))
        if (line.trim().split(RegExp(r'\s+')) case [final hash, final file]
            when file.replaceFirst('*', '') == name)
          hash.toLowerCase(),
    ].firstOrNull;
    if (want == null) throw AppError.updateNoChecksum(name);
    final file = await _downloader.fetch(
      installer,
      '$downloads/$name',
      cancel: _cancel = CancelToken(),
      onProgress: onProgress,
    );
    if (file == null) return null;
    if (await engine.sha256Of(file) != want) {
      File(file).deleteSync();
      throw AppError.checksumMismatch(name);
    }
    return file;
  });

  /// SU2: the checksums at [sums], as text, once their [signature] proves
  /// them Bodega's; before that, nothing is downloaded but the two.
  Future<String> _signed(String sums, String? signature) async {
    final file = Uri.parse(sums).pathSegments.last;
    if (signature == null) throw AppError.updateNoSignature('$file.sig');
    final dir = Directory.systemTemp.createTempSync('bodega-sums');
    try {
      Future<String> fetch(String url, String to) async {
        final bytes = (await _dio.get<List<int>>(
          url,
          options: Options(responseType: ResponseType.bytes),
        )).data!;
        return (File('${dir.path}/$to')..writeAsBytesSync(bytes)).path;
      }

      final listing = await fetch(sums, file);
      final sig = await fetch(signature, '$file.sig');
      final bool good;
      try {
        good = await engine.verifySignature(listing, sig, publicKey);
      } on engine.NotAvailable {
        throw const AppError.updateNoOpenssl();
      }
      if (!good) throw AppError.updateBadSignature(file);
      return utf8.decode(File(listing).readAsBytesSync());
    } finally {
      dir.deleteSync(recursive: true);
    }
  }

  @override
  void cancel() => _cancel?.cancel();

  @override
  Future<Either<AppError, Unit>> install(String file) =>
      repositoryCall(() async {
        final (command, args) = await prepare(file);
        await Process.start(command, args, mode: ProcessStartMode.detached);
        return unit;
      });

  @override
  void quit() => exit(0);

  /// A4: puts the new version beside the running one and says what to run
  /// once the app closes (design §3, §4). Touches nothing else (A5).
  @visibleForTesting
  Future<(String, List<String>)> prepare(String file) async {
    // windows-rooms WR8: the installer asks for UAC, replaces the app and
    // opens it again.
    if (os == 'windows') return (file, const ['/SILENT']);
    if (environment['APPIMAGE'] case final appImage? when os == 'linux') {
      final next = '$appImage.new';
      File(file).copySync(next);
      await _run('chmod', ['755', next]);
      // Linux lets a running executable be replaced by a rename.
      File(next).renameSync(appImage);
      File(file).deleteSync();
      return (appImage, <String>[]);
    }
    if (os != 'macos' || !appPath.endsWith('.app')) {
      throw const AppError.updateNotInstallable();
    }
    final parent = Directory(appPath).parent.path;
    try {
      File('$parent/.bodega-write-test')
        ..writeAsStringSync('')
        ..deleteSync();
    } on FileSystemException {
      throw AppError.updateNotWritable(parent);
    }
    final staged = '$parent/.Bodega-update.app';
    final mount = Directory.systemTemp.createTempSync('bodega-update').path;
    try {
      await _run('/usr/bin/hdiutil', [
        'attach',
        '-nobrowse',
        '-readonly',
        '-mountpoint',
        mount,
        file,
      ]);
    } catch (_) {
      // Nothing got mounted, so the folder is still empty: it goes, and the
      // attach's error is what the caller gets.
      Directory(mount).deleteSync();
      rethrow;
    }
    try {
      final app = Directory(mount)
          .listSync()
          .whereType<Directory>()
          .where((dir) => dir.path.endsWith('.app'))
          .firstOrNull;
      if (app == null) throw AppError.incompleteArchive(file, 'Bodega.app');
      if (Directory(staged).existsSync()) {
        Directory(staged).deleteSync(recursive: true);
      }
      await _run('/usr/bin/ditto', [app.path, staged]);
    } finally {
      await Process.run('/usr/bin/hdiutil', ['detach', mount]);
      try {
        Directory(mount).deleteSync();
      } on FileSystemException {
        // Detaching removed it.
      }
    }
    File(file).deleteSync();
    final script = File('$downloads/swap.sh')
      ..createSync(recursive: true)
      ..writeAsStringSync(_swap);
    return ('/bin/sh', [script.path, '$pid', appPath, staged]);
  }
}

/// `X.Y.Z`, with or without `v`, as numbers; null for anything else.
List<int>? _semver(String text) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(text.trim());
  return match == null
      ? null
      : [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
}

int _compare(List<int> a, List<int> b) {
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i].compareTo(b[i]);
  }
  return 0;
}

/// Runs [exe]; a failure is [AppError.processFailed] for [exe], with what it
/// printed to stderr as the detail (E13).
Future<void> _run(String exe, List<String> args) async {
  final result = await Process.run(exe, args);
  if (result.exitCode != 0) {
    final said = '${result.stderr}'.trim();
    throw AppError.processFailed(
      exe,
      result.exitCode,
      detail: said.isEmpty ? null : said,
    );
  }
}
