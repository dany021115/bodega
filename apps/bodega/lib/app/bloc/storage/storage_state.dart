part of 'storage_bloc.dart';

@freezed
abstract class StorageState with _$StorageState {
  const factory StorageState({
    /// The data folder, null until it is read.
    String? folder,

    /// What the download cache takes, in bytes.
    @Default(0) int downloads,
    AppError? error,
  }) = _StorageState;
}
