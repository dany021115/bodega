part of 'storage_bloc.dart';

@freezed
abstract class StorageState with _$StorageState {
  const factory StorageState({
    /// The data folder, null until it is read.
    String? folder,

    /// What the download cache takes, in bytes.
    @Default(0) int downloads,

    /// The folder used once Bodega is reopened, when it differs.
    String? next,

    /// Whether a folder other than the default is saved.
    @Default(false) bool custom,
    AppError? error,
  }) = _StorageState;
}
