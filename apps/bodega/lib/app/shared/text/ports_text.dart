import 'package:bodega/domain/entities/port_socket.dart';

// The protocols and TCP states of the ports dialog. They are protocol terms,
// shown as lsof and netstat show them, never translated (AP13). One case per
// code and no default: a code added to the domain fails the build here.

/// `TCP` or `UDP`.
String protocolText(PortProtocol protocol) => switch (protocol) {
  PortProtocol.tcp => 'TCP',
  PortProtocol.udp => 'UDP',
};

/// A TCP state's standard name: `LISTEN`, `ESTABLISHED`…
String tcpStateText(TcpState state) => switch (state) {
  TcpState.listen => 'LISTEN',
  TcpState.established => 'ESTABLISHED',
  TcpState.synSent => 'SYN_SENT',
  TcpState.synReceived => 'SYN_RECEIVED',
  TcpState.finWait1 => 'FIN_WAIT_1',
  TcpState.finWait2 => 'FIN_WAIT_2',
  TcpState.closeWait => 'CLOSE_WAIT',
  TcpState.closing => 'CLOSING',
  TcpState.lastAck => 'LAST_ACK',
  TcpState.timeWait => 'TIME_WAIT',
  TcpState.closed => 'CLOSED',
  TcpState.other => 'UNKNOWN',
};
