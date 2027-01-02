import 'package:freezed_annotation/freezed_annotation.dart';

part 'android_settings.freezed.dart';

/// Android's settings, with the values each may take (android-support AN17).
@freezed
abstract class AndroidSettings with _$AndroidSettings {
  const factory AndroidSettings({
    /// The screen's height: its width follows, at 16:9.
    required int height,
    required int fps,

    /// In MiB.
    required int memory,
    required int cores,
    required List<int> heights,
    required List<int> fpsChoices,
    required List<int> memories,
    required List<int> coreChoices,

    /// Something saved waits for Android's next start.
    @Default(false) bool restart,
  }) = _AndroidSettings;
}
