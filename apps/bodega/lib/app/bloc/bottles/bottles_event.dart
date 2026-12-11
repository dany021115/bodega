part of 'bottles_bloc.dart';

@freezed
sealed class BottlesEvent with _$BottlesEvent {
  const factory BottlesEvent.load() = BottlesLoadEvent;

  /// Copies [name] as [newName]. With [stop], an open bottle is closed first.
  const factory BottlesEvent.duplicate(
    String name,
    String newName, {
    @Default(false) bool stop,
  }) = BottlesDuplicateEvent;

  /// Saves [name] as the archive [file]. With [stop], an open bottle is closed
  /// first.
  const factory BottlesEvent.export(
    String name,
    String file, {
    @Default(false) bool stop,
  }) = BottlesExportEvent;

  /// Makes a bottle of the archive [file].
  const factory BottlesEvent.import(String file) = BottlesImportEvent;
}
