import 'dart:io';

import 'package:bodega/data/service/downloader.dart';
import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/data/service/signed_sums.dart';
import 'package:bodega/domain/entities/android_app.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_settings.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/android_repository.dart';
import 'package:dio/dio.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

/// About what the engine's zip takes: only to tell the user before.
const _engineBytes = 10 * 1000 * 1000;

@LazySingleton(as: AndroidRepository)
class AndroidRepositoryImpl implements AndroidRepository {
  final EngineHome _home;
  final Dio _dio;
  final Downloader _downloader;
  CancelToken? _cancel;
  bool _cancelled = false;

  AndroidRepositoryImpl(this._home, this._dio, this._downloader);

  /// The release the engine comes from, its key, and who gives the image's
  /// link: a test's.
  @visibleForTesting
  String release = engine.androidEngine.release;
  @visibleForTesting
  String publicKey = releasePublicKey;
  @visibleForTesting
  Future<String> Function(String home) imageUrl = engine.androidImageUrl;

  String get _downloads => '${_home.path}/android/downloads';

  @override
  Future<Either<AppError, AndroidStatus>> status() => repositoryCall(() async {
    final here = await engine.androidStatus(_home.path);
    return AndroidStatus(
      engine: here.engine,
      newEngine: engine.androidEngine.version,
      android: engine.androidImage.android,
      image: here.image,
      running: here.running,
      google: here.google,
      apps: [
        for (final app in engine.androidApps(_home.path))
          AndroidApp(
            package: app.package,
            label: app.label,
            icon: app.icon,
            played: app.played,
          ),
      ],
      bytes: here.bytes,
      download: _engineBytes + engine.androidImage.bytes,
      disk: engine.androidDisk,
      googleDownload: engine.androidGoogleBytes,
      googleDisk: engine.androidGoogleDisk,
      needsMacos:
          engine.hostPlatform.androidBlock == engine.RuntimeBlock.macosTooOld
          ? engine.androidEngine.minimumMacos
          : null,
    );
  });

  /// AN2: with less than [bytes] free, nothing starts.
  Future<void> _requireSpace(int bytes) async {
    final free = await _downloader.freeSpace(_home.path);
    if (free != null && free < bytes) {
      throw AppError.notEnoughSpace(bytes, free);
    }
  }

  Future<String> _fetch(
    String url,
    String file,
    AndroidStep step,
    AndroidProgress onProgress,
  ) async {
    // The user may cancel between two downloads.
    if (_cancelled) throw const AppError.cancelled();
    onProgress(step, null);
    var shown = -1;
    final path = await _downloader.fetch(
      url,
      '$_downloads/$file',
      cancel: _cancel = CancelToken(),
      keepPart: true,
      onProgress: (received, total) {
        // Each chunk calls this: a thousandth at a time is enough to draw.
        final part = total == null ? null : received * 1000 ~/ total;
        if (part == null || part == shown) return;
        shown = part;
        onProgress(step, part / 1000);
      },
    );
    if (path == null) throw const AppError.cancelled();
    return path;
  }

  @override
  Future<Either<AppError, Unit>> install(
    AndroidProgress onProgress, {
    bool google = false,
  }) => repositoryCall(() async {
    _cancelled = false;
    final home = _home.path;
    Directory(_downloads).createSync(recursive: true);
    final here = await engine.androidStatus(home);
    if (!here.image) {
      await _requireSpace(
        engine.androidDisk + (google ? engine.androidGoogleDisk : 0),
      );
    }
    if (here.engine != engine.androidEngine.version) {
      final name = engine.androidEngine.file;
      onProgress(AndroidStep.downloadingEngine, null);
      final want = await signedSum(
        _dio,
        name,
        sums: '$release/SHA256SUMS-android',
        signature: '$release/SHA256SUMS-android.sig',
        publicKey: publicKey,
      );
      final zip = await _fetch(
        '$release/$name',
        name,
        AndroidStep.downloadingEngine,
        onProgress,
      );
      if (await engine.sha256Of(zip) != want) {
        File(zip).deleteSync();
        throw AppError.checksumMismatch(name);
      }
      onProgress(AndroidStep.installingEngine, null);
      await engine.installAndroidEngine(home, zip);
      File(zip).deleteSync();
    }
    if (!here.image) {
      final name = engine.androidImage.file;
      final whole = File('$_downloads/$name');
      final zip = whole.existsSync()
          ? whole.path
          : await _fetch(
              await imageUrl(home),
              name,
              AndroidStep.downloadingAndroid,
              onProgress,
            );
      onProgress(AndroidStep.unpackingAndroid, null);
      await engine.installAndroidImage(
        home,
        zip,
        onProgress: (fraction) =>
            onProgress(AndroidStep.unpackingAndroid, fraction),
      );
      File(zip).deleteSync();
    }
    return unit;
  });

  @override
  void cancel() {
    _cancelled = true;
    _cancel?.cancel();
    // With no Google Play install running there is nothing to stop.
    engine.cancelAndroidGoogle(_home.path).ignore();
  }

  @override
  Future<Either<AppError, AndroidLive>> live() => repositoryCall(() async {
    final ui = await engine.androidUi(_home.path);
    if (ui == null) return const AndroidLive();
    return AndroidLive(
      power: switch (ui.state) {
        'starting' => AndroidPower.starting,
        'running' || 'suspending' || 'suspended' => AndroidPower.running,
        'failed' => AndroidPower.failed,
        _ => AndroidPower.off,
      },
      detail: ui.detail,
      place: ui.place,
      tabs: [
        for (final tab in ui.tabs)
          AndroidApp(package: tab.package, label: tab.label, icon: tab.icon),
      ],
      turn: ui.turn,
      screen: ui.screen,
      window: ui.window,
      controls: ui.controls,
      writing: ui.writing,
    );
  });

  @override
  Future<Either<AppError, Unit>> choose(String place, {String? language}) =>
      repositoryCall(() async {
        await engine.chooseAndroid(_home.path, place, language: language);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> tell(AndroidOrder order, {String? package}) =>
      repositoryCall(() async {
        await engine.tellAndroid(_home.path, order.name, package: package);
        return unit;
      });

  @override
  Future<Either<AppError, String>> screenshot() =>
      repositoryCall(() => engine.androidScreenshot(_home.path));

  AndroidSettings _settings(engine.AndroidSettings said) => AndroidSettings(
    height: said.height,
    fps: said.fps,
    memory: said.memory,
    cores: said.cores,
    heights: said.heights,
    fpsChoices: said.fpsChoices,
    memories: said.memories,
    coreChoices: said.coreChoices,
    restart: said.restart,
  );

  @override
  Future<Either<AppError, AndroidSettings>> settings() => repositoryCall(
    () async => _settings(await engine.androidSettings(_home.path)),
  );

  @override
  Future<Either<AppError, AndroidSettings>> configure(
    AndroidSettings settings,
  ) => repositoryCall(
    () async => _settings(
      await engine.androidSettings(
        _home.path,
        height: settings.height,
        fps: settings.fps,
        memory: settings.memory,
        cores: settings.cores,
      ),
    ),
  );

  @override
  Future<Either<AppError, Unit>> open({String? package, String? language}) =>
      repositoryCall(() async {
        await engine.openAndroid(
          _home.path,
          package: package,
          language: language,
        );
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> stop() => repositoryCall(() async {
    await engine.stopAndroid(_home.path);
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> installApp(
    String path,
    AndroidProgress onProgress,
  ) => repositoryCall(() async {
    onProgress(AndroidStep.installingApp, null);
    await engine.installAndroidApp(
      _home.path,
      path,
      onProgress: (fraction) => onProgress(AndroidStep.installingApp, fraction),
    );
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> setGoogle(
    bool on,
    AndroidProgress onProgress,
  ) => repositoryCall(() async {
    _cancelled = false;
    final step = on ? AndroidStep.installingGoogle : AndroidStep.removingGoogle;
    if (on) await _requireSpace(engine.androidGoogleDisk);
    onProgress(step, null);
    try {
      await engine.setAndroidGoogle(
        _home.path,
        on,
        onProgress: (fraction) => onProgress(step, fraction),
      );
    } on engine.AndroidFailed {
      if (_cancelled) throw const AppError.cancelled();
      rethrow;
    }
    return unit;
  });

  @override
  Future<Either<AppError, Unit>> remove({required bool everything}) =>
      repositoryCall(() async {
        await engine.removeAndroid(_home.path, everything: everything);
        final downloads = Directory(_downloads);
        if (downloads.existsSync()) downloads.deleteSync(recursive: true);
        return unit;
      });
}
