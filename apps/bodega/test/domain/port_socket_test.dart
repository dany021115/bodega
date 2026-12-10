import 'package:bodega/domain/entities/port_socket.dart';
import 'package:flutter_test/flutter_test.dart';

PortSocket _listen(String address, int port, {bool ipv6 = false}) => PortSocket(
  protocol: PortProtocol.tcp,
  ipv6: ipv6,
  address: address,
  port: port,
  state: TcpState.listen,
);

void main() {
  group('AP10 open in browser', () {
    test('on any address: 127.0.0.1, or [::1] over IPv6', () {
      expect(
        _listen('*', 51557).browserUri,
        Uri.parse('http://127.0.0.1:51557/'),
      );
      expect(
        _listen('*', 8080, ipv6: true).browserUri,
        Uri.parse('http://[::1]:8080/'),
      );
    });

    test('bound to one address: that one, which is all it answers on', () {
      expect(
        _listen('192.168.1.20', 3074).browserUri,
        Uri.parse('http://192.168.1.20:3074/'),
      );
      expect(
        _listen('::1', 8080, ipv6: true).browserUri,
        Uri.parse('http://[::1]:8080/'),
      );
    });
  });

  group('AP10 copy', () {
    const lan = ['192.168.1.20', '10.147.17.5'];

    test('on any address: the first LAN address, which friends reach', () {
      expect(_listen('*', 51557).copyText(lan), '192.168.1.20:51557');
      expect(
        _listen('*', 51557, ipv6: true).copyText(lan),
        '192.168.1.20:51557',
      );
      expect(_listen('*', 51557).copyText(const []), '127.0.0.1:51557');
    });

    test('bound to one address: that one', () {
      expect(_listen('127.0.0.1', 7768).copyText(lan), '127.0.0.1:7768');
      expect(
        _listen('fe80::1', 7000, ipv6: true).copyText(lan),
        '[fe80::1]:7000',
      );
    });
  });

  test('AP9 listening TCP and UDP are open; the rest are connections', () {
    expect(_listen('*', 1).open, isTrue);
    expect(
      const PortSocket(protocol: PortProtocol.udp, address: '*', port: 2).open,
      isTrue,
    );
    expect(
      const PortSocket(
        protocol: PortProtocol.tcp,
        address: '127.0.0.1',
        port: 3,
        remoteAddress: '127.0.0.1',
        remotePort: 4,
        state: TcpState.established,
      ).open,
      isFalse,
    );
  });
}
