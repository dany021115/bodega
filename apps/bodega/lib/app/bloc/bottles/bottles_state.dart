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

    /// The bottle being saved as a file, and whether one is being made of a
    /// file. One job runs at a time, whichever it is.
    String? exporting,
    @Default(false) bool importing,

    /// How the last export or import ended, told once per [transferId]: the
    /// bottle and the file's name of an export, the new bottle's name of an
    /// import, or why it failed.
    ({String bottle, String file})? exported,
    String? imported,
    AppError? transferError,
    @Default(0) int transferId,
  }) = _BottlesState;

  const BottlesState._();

  /// Whether a copy, an export or an import runs: only one does at a time.
  bool get working => duplicating != null || exporting != null || importing;
}
