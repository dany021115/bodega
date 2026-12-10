part of 'bottle_files_bloc.dart';

@freezed
sealed class BottleFilesEvent with _$BottleFilesEvent {
  /// The bottle the browser was opened for: its `C:\` and its apps' keys.
  const factory BottleFilesEvent.load(String bottle) = BottleFilesLoadEvent;

  /// A folder, from a click on it or on the breadcrumb (BF7).
  const factory BottleFilesEvent.open(String windowsPath) =
      BottleFilesOpenEvent;

  /// The folder above the current one.
  const factory BottleFilesEvent.up() = BottleFilesUpEvent;

  /// The search field, when the user presses Enter; empty text ends the
  /// search (BF8).
  const factory BottleFilesEvent.search(String text) = BottleFilesSearchEvent;
}
