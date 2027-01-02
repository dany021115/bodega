import 'package:freezed_annotation/freezed_annotation.dart';

part 'port_socket.freezed.dart';

/// A socket's transport (AP1).
enum PortProtocol { tcp, udp }

/// A TCP socket's state (AP2): the engine's `TcpState`, which `data/` maps
/// here. [other] is any state the host names beyond these.
enum TcpState {
  listen,
  established,
  synSent,
  synReceived,
  finWait1,
  finWait2,
  closeWait,
  closing,
  lastAck,
  timeWait,
  closed,
  other,
}

/// One TCP or UDP socket of a process (AP2). [address] is `*` for any
/// address; a socket that is not connected has no remote end, and a UDP one
/// has no [state].
@freezed
abstract class PortSocket with _$PortSocket {
  const PortSocket._();

  const factory PortSocket({
    required PortProtocol protocol,
    @Default(false) bool ipv6,
    required String address,
    required int port,
    String? remoteAddress,
    int? remotePort,
    TcpState? state,
  }) = _PortSocket;

  /// A TCP socket that waits for connections: a browser or a friend can
  /// reach it (AP10).
  bool get listening =>
      protocol == PortProtocol.tcp && state == TcpState.listen;

  /// TCP in LISTEN and UDP: what the dialog lists before connections (AP9).
  bool get open => listening || protocol == PortProtocol.udp;

  /// Whether it takes connections on every address of the computer.
  bool get anyAddress => address == '*';

  /// `<address>:<port>`, an IPv6 address in brackets.
  String get local => hostPort(address, port, ipv6: ipv6);

  /// The other end, or null when it is not connected.
  String? get remote => switch ((remoteAddress, remotePort)) {
    (final address?, final port?) => hostPort(address, port, ipv6: ipv6),
    _ => null,
  };

  /// The page a browser on this computer opens for it (AP10): on 127.0.0.1
  /// (`[::1]` over IPv6) for a socket on any address, on its own address
  /// otherwise, which is the only one it answers on.
  Uri get browserUri {
    final host = anyAddress ? (ipv6 ? '::1' : '127.0.0.1') : address;
    return Uri.parse('http://${hostPort(host, port, ipv6: ipv6)}/');
  }

  /// What "Copy" puts on the clipboard (AP10): for a socket on any address,
  /// the first of [lan], the one friends reach, or 127.0.0.1 without one;
  /// its own address otherwise.
  String copyText(List<String> lan) => anyAddress
      ? hostPort(lan.firstOrNull ?? '127.0.0.1', port, ipv6: false)
      : local;
}

/// `<address>:<port>`, an IPv6 address other than `*` in brackets.
String hostPort(String address, int port, {required bool ipv6}) =>
    ipv6 && address != '*' ? '[$address]:$port' : '$address:$port';
