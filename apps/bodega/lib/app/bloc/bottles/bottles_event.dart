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
}
