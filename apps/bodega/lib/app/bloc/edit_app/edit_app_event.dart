part of 'edit_app_bloc.dart';

@freezed
sealed class EditAppEvent with _$EditAppEvent {
  const factory EditAppEvent.start(LibraryApp app) = EditAppStartEvent;

  /// The form as the user leaves it.
  const factory EditAppEvent.changed(EditAppState state) = EditAppChangedEvent;

  /// The form as the application came.
  const factory EditAppEvent.reset() = EditAppResetEvent;
  const factory EditAppEvent.submit() = EditAppSubmitEvent;
}
