part of 'storage_bloc.dart';

@freezed
sealed class StorageEvent with _$StorageEvent {
  const factory StorageEvent.load() = LoadStorageEvent;
  const factory StorageEvent.clearDownloads() = ClearDownloadsEvent;
}
