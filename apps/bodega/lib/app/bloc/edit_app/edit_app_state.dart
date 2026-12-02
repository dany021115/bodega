part of 'edit_app_bloc.dart';

@freezed
abstract class EditAppState with _$EditAppState {
  const factory EditAppState({
    LibraryApp? app,
    @Default('') String title,
    @Default('') String args,

    /// `NAME=value`, one per line.
    @Default('') String env,

    /// The program's fixed backend, `auto` for none (EA2).
    @Default('auto') String backend,

    /// The picture chosen now, still where the user has it.
    String? icon,
    @Default(false) bool resetIcon,
    @Default(false) bool isSaving,
    @Default(false) bool saved,
    AppError? error,
  }) = _EditAppState;
}
