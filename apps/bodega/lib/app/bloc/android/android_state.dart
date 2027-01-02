part of 'android_bloc.dart';

@freezed
abstract class AndroidState with _$AndroidState {
  const factory AndroidState({
    /// Null until a read succeeds. One that fails keeps the last.
    AndroidStatus? status,

    /// How it shows now (AN19).
    @Default(AndroidLive()) AndroidLive live,
    AndroidSettings? settings,

    /// Where the last picture was saved.
    String? screenshot,

    /// What runs, or null; and how far it is, null while it cannot be told.
    AndroidStep? step,
    double? fraction,

    /// Grows with each app installed, for the page to say so.
    @Default(0) int added,
    AppError? error,
  }) = _AndroidState;
}
