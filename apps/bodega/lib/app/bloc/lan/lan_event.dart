part of 'lan_bloc.dart';

@freezed
sealed class LanEvent with _$LanEvent {
  /// Whether the helper is installed, and the name last used.
  const factory LanEvent.check() = CheckLanEvent;
  const factory LanEvent.install() = InstallLanEvent;
  const factory LanEvent.uninstall() = UninstallLanEvent;
  const factory LanEvent.open(String name) = OpenLanEvent;
  const factory LanEvent.join(String code, String name) = JoinLanEvent;
  const factory LanEvent.leave() = LeaveLanEvent;
}
