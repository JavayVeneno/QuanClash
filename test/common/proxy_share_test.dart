import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/proxy_share.dart';

void main() {
  group('proxy_share codec', () {
    test('detects built-in policies', () {
      expect(isBuiltinProxyName('DIRECT'), isTrue);
      expect(isBuiltinProxyName('reject'), isTrue);
      expect(isBuiltinProxyName('REJECT-DROP'), isTrue);
      expect(isBuiltinProxyName('PASS'), isTrue);
      expect(isBuiltinProxyName('COMPATIBLE'), isTrue);
      expect(isBuiltinProxyName('HK-01'), isFalse);
    });

    test('round-trips all supported proxy protocols', () {
      final cases = <Map<String, dynamic>>[
        {
          'name': 'SS Node',
          'type': 'ss',
          'server': 'ss.example.com',
          'port': 8388,
          'cipher': 'aes-256-gcm',
          'password': 'pw:1',
          'udp-over-tcp': true,
          'plugin': 'obfs',
          'plugin-opts': {'mode': 'http', 'host': 'bing.com'},
        },
        {
          'name': 'SSR Node',
          'type': 'ssr',
          'server': 'ssr.example.com',
          'port': 8389,
          'cipher': 'aes-256-cfb',
          'password': 'ssrpw',
          'protocol': 'auth_aes128_md5',
          'obfs': 'tls1.2_ticket_auth',
          'obfs-param': 'obfs.example.com',
        },
        {
          'name': 'VMess WS',
          'type': 'vmess',
          'server': 'vm.example.com',
          'port': 443,
          'uuid': '11111111-1111-1111-1111-111111111111',
          'alterId': 0,
          'cipher': 'auto',
          'tls': true,
          'servername': 'vm.cdn.com',
          'network': 'ws',
          'ws-opts': {
            'path': '/v2',
            'headers': {'Host': 'vm.cdn.com'},
          },
          'alpn': ['h2', 'http/1.1'],
          'client-fingerprint': 'chrome',
        },
        {
          'name': 'VLESS Reality',
          'type': 'vless',
          'server': 'vl.example.com',
          'port': 443,
          'uuid': '22222222-2222-2222-2222-222222222222',
          'tls': true,
          'servername': 'www.apple.com',
          'flow': 'xtls-rprx-vision',
          'client-fingerprint': 'safari',
          'reality-opts': {'public-key': 'MYPUBKEY', 'short-id': 'abcdef'},
        },
        {
          'name': 'Trojan gRPC',
          'type': 'trojan',
          'server': 'tr.example.com',
          'port': 443,
          'password': 'trpw',
          'sni': 'tr.example.com',
          'network': 'grpc',
          'grpc-opts': {'grpc-service-name': 'mygrpc'},
          'alpn': ['h2'],
        },
        {
          'name': 'Hy2 Node',
          'type': 'hysteria2',
          'server': 'hy2.example.com',
          'port': 443,
          'password': 'hy2pw',
          'sni': 'hy2.example.com',
          'obfs': 'salamander',
          'obfs-password': 'obfspw',
          'skip-cert-verify': true,
          'ports': '20000-30000',
        },
        {
          'name': 'Hy1 Node',
          'type': 'hysteria',
          'server': 'hy1.example.com',
          'port': 443,
          'protocol': 'wechat-video',
          'auth-str': 'auth123',
          'sni': 'hy1.example.com',
          'up': '50 Mbps',
          'down': '200 Mbps',
          'skip-cert-verify': true,
        },
        {
          'name': 'TUIC v5',
          'type': 'tuic',
          'server': 'tuic.example.com',
          'port': 443,
          'uuid': '33333333-3333-3333-3333-333333333333',
          'password': 'tpw',
          'sni': 'tuic.example.com',
          'congestion-controller': 'bbr',
          'udp-relay-mode': 'native',
          'alpn': ['h3'],
          'disable-sni': true,
        },
        {
          'name': 'AnyTLS Node',
          'type': 'anytls',
          'server': 'any.example.com',
          'port': 443,
          'password': 'anypw',
          'sni': 'any.example.com',
          'skip-cert-verify': true,
          'fingerprint': 'SHA256:abc',
        },
        {
          'name': 'SOCKS5 Node',
          'type': 'socks5',
          'server': '1.2.3.4',
          'port': 1080,
          'username': 'user',
          'password': 'pw',
        },
        {
          'name': 'HTTPS Node',
          'type': 'http',
          'server': 'proxy.example.com',
          'port': 8443,
          'tls': true,
          'username': 'u',
          'password': 'p',
        },
        {
          'name': 'WG Node',
          'type': 'wireguard',
          'server': 'wg.example.com',
          'port': 51820,
          'private-key': 'privKey=',
          'public-key': 'pubKey=',
          'pre-shared-key': 'psk=',
          'ip': '10.0.0.2/32',
          'mtu': 1280,
          'reserved': [1, 2, 3],
        },
      ];

      for (final original in cases) {
        final uri = proxyMapToShareUri(original);
        expect(uri, isNotNull, reason: 'Expected URI for ${original['type']}');
        final decoded = parseProxyShareUri(uri!);
        expect(decoded, isNotNull, reason: 'Failed to decode $uri');
        expect(decoded!['name'], original['name']);
        expect(decoded['type'], original['type']);
        expect(decoded['server'], original['server']);
        expect(decoded['port'], original['port']);
      }

      expect(
        proxyMapToShareUri({
          'name': 'Snell Node',
          'type': 'snell',
          'server': 'snell.example.com',
          'port': 443,
          'psk': 'abc',
        }),
        isNull,
      );
    });

    test('parses base64 URIs, YAML snippets, and inserts surgically', () {
      const baseYaml = '''
mixed-port: 7890
proxies:
  - { name: "Tokyo 01", type: trojan, server: jp.example.com, port: 443, password: pw }
proxy-groups:
  - name: "Auto"
    type: url-test
    include-all: true
    url: https://www.gstatic.com/generate_204
  - name: "Main Select"
    type: select
    proxies:
      - "Tokyo 01"
      - "DIRECT"
rules:
  - MATCH,Main Select
''';

      const uris = '''
trojan://pw2@jp2.example.com:443?sni=jp2.example.com#Tokyo 01
vless://11111111-1111-1111-1111-111111111111@sg.example.com:443?security=tls&sni=sg.example.com#Singapore 01
''';
      final b64 = base64Encode(utf8.encode(uris));
      final parsedB64 = parseClipboardProxyNodes(b64);
      expect(parsedB64.length, 2);

      final inserted = insertProxiesIntoYaml(
        baseYaml,
        parsedB64,
        targetGroupName: 'Auto',
      );
      expect(inserted.insertedNames, ['Tokyo 01 (2)', 'Singapore 01']);
      expect(inserted.yaml, contains('"Tokyo 01 (2)"'));
      expect(inserted.yaml, contains('"Singapore 01"'));
      expect(inserted.yaml, contains('MATCH,Main Select'));

      const bareSnippet = '''
name: "Bare Trojan"
type: trojan
server: bare.example.com
port: 443
password: secret
''';
      final parsedBare = parseClipboardProxyNodes(bareSnippet);
      expect(parsedBare.length, 1);
      expect(parsedBare.first['name'], 'Bare Trojan');

      const emptyYaml = '''
proxies: []
proxy-groups:
  - name: "Proxy"
    type: select
    proxies: ["DIRECT"]
''';
      final insertedEmpty = insertProxiesIntoYaml(
        emptyYaml,
        parsedBare,
        targetGroupName: 'Proxy',
      );
      expect(insertedEmpty.insertedNames, ['Bare Trojan']);
      expect(insertedEmpty.yaml, contains('"Bare Trojan"'));
    });
  });
}
