part of 'bottles_bloc.dart';

@freezed
abstract class BottlesState with _$BottlesState {
  const factory BottlesState({
    @Default(true) bool isLoading,
    @Default([]) List<Bottle> bottles,
    AppError? error,

    /// The bottle being copied. This bloc outlives the pages, so leaving one
    /// loses nothing of the copy's result.
    String? duplicating,

    /// How the last copy ended, told once per [duplicateId]: the new bottle's
    /// name, or why it failed.
    String? duplicated,
    AppError? duplicateError,
    @Default(0) int duplicateId,
  }) = _BottlesState;
}
