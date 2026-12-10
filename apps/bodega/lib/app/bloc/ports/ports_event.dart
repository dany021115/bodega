part of 'ports_bloc.dart';

@freezed
sealed class PortsEvent with _$PortsEvent {
  /// Reads the ports of [bottle] now and every [PortsBloc.refreshEvery]; the
  /// app's exe, [exe], puts its own processes first.
  const factory PortsEvent.start(String bottle, String exe) = PortsStartEvent;
  const factory PortsEvent.refresh() = PortsRefreshEvent;

  /// The app is no longer running: no more reads (AP12).
  const factory PortsEvent.stop() = PortsStopEvent;
}
