part of 'ports_bloc.dart';

@freezed
abstract class PortsState with _$PortsState {
  const PortsState._();

  const factory PortsState({
    String? bottle,

    /// The app's exe, as Windows sees it or as a path of the computer.
    @Default('') String exe,
    @Default(true) bool isLoading,
    BottlePorts? ports,

    /// The app stopped running, so the list is no longer read (AP12).
    @Default(false) bool stopped,
    AppError? error,
  }) = _PortsState;

  /// The processes the dialog lists, the app's own first (AP9).
  List<ProcessPorts> get processes => ports?.forApp(exe) ?? const [];
}
