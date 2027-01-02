import 'package:bodega/domain/entities/android_app.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'android_status.freezed.dart';

/// What of Android is on this Mac, and what installing it takes
/// (android-support AN2).
@freezed
abstract class AndroidStatus with _$AndroidStatus {
  const AndroidStatus._();

  const factory AndroidStatus({
    /// The installed engine's version, or null; and the one this Bodega
    /// installs.
    String? engine,
    required String newEngine,

    /// Android's own version, as `17`, and whether it is unpacked.
    required String android,
    @Default(false) bool image,
    @Default(false) bool running,
    @Default(false) bool google,

    /// The installed apps, the last played first, also with it stopped.
    @Default([]) List<AndroidApp> apps,

    /// What it all takes on disk now.
    @Default(0) int bytes,

    /// What installing downloads, and the free disk it needs.
    required int download,
    required int disk,
    required int googleDownload,
    required int googleDisk,

    /// The macOS it needs, when this Mac's is older (AN1).
    String? needsMacos,
  }) = _AndroidStatus;

  bool get installed => engine != null && image;
  bool get updatable => installed && engine != newEngine;
}

/// The kinds of file Android installs (AN5).
const androidExtensions = ['apk', 'xapk', 'apkm', 'apks'];

bool isAndroidFile(String path) =>
    androidExtensions.contains(path.split('.').last.toLowerCase());
