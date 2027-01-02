import 'package:freezed_annotation/freezed_annotation.dart';

part 'android_app.freezed.dart';

/// An app installed in Android (android-support AN7).
@freezed
abstract class AndroidApp with _$AndroidApp {
  const factory AndroidApp({
    /// As `com.example.game`.
    required String package,
    required String label,

    /// A PNG's path.
    String? icon,

    /// When it was last in front.
    DateTime? played,
  }) = _AndroidApp;
}
