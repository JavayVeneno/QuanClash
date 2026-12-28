import 'package:quanclash/common/webrtc_config.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildWebRtcProtectionRules', () {
    test('returns empty list when mode is off', () {
      expect(
        buildWebRtcProtectionRules(mode: WebRtcProtectionMode.off),
        isEmpty,
      );
    });

    test('rejects STUN/TURN ports and hostnames in strict block mode', () {
      final rules = buildWebRtcProtectionRules(
        mode: WebRtcProtectionMode.block,
        proxyTarget: 'ProxyGroup',
      );
      expect(rules, isNotEmpty);
      expect(rules, contains('DST-PORT,3478,REJECT'));
      expect(rules, contains('DST-PORT,5349,REJECT'));
      expect(rules, contains('AND,((NETWORK,UDP),(DST-PORT,19302-19309)),REJECT'));
      expect(
        rules.where((r) => r.contains('DOMAIN-REGEX') && r.endsWith(',REJECT')),
        hasLength(4),
      );
      // Every AND rule must have balanced parens and no nested parens inside
      // DOMAIN-REGEX so Mihomo's logic parser never splits inside a regex.
      for (final rule in rules.where((r) => r.startsWith('AND,'))) {
        final opens = '('.allMatches(rule).length;
        final closes = ')'.allMatches(rule).length;
        expect(opens, equals(closes));
        expect(opens, equals(3));
      }
    });

    test('routes STUN/TURN through active proxy in proxy mode', () {
      final rules = buildWebRtcProtectionRules(
        mode: WebRtcProtectionMode.proxy,
        proxyTarget: 'AutoSelect',
      );
      expect(rules, contains('DST-PORT,3478,AutoSelect'));
      expect(
        rules,
        contains('AND,((NETWORK,UDP),(DST-PORT,19302-19309)),AutoSelect'),
      );
      expect(rules.every((r) => r.endsWith(',AutoSelect')), isTrue);
    });

    test('falls back to REJECT in proxy mode when proxyTarget is empty or DIRECT', () {
      final emptyRules = buildWebRtcProtectionRules(
        mode: WebRtcProtectionMode.proxy,
        proxyTarget: '',
      );
      final directRules = buildWebRtcProtectionRules(
        mode: WebRtcProtectionMode.proxy,
        proxyTarget: 'DIRECT',
      );
      expect(emptyRules.every((r) => r.endsWith(',REJECT')), isTrue);
      expect(directRules.every((r) => r.endsWith(',REJECT')), isTrue);
    });
  });

  group('prependWebRtcProtectionRules', () {
    test('prepends WebRTC rules ahead of GEOIP,CN,DIRECT without duplicates', () {
      const existing = [
        'DST-PORT,3478,REJECT',
        'GEOIP,CN,DIRECT',
        'MATCH,PROXY',
      ];
      final result = prependWebRtcProtectionRules(
        existing,
        mode: WebRtcProtectionMode.block,
      );
      expect(result.first, equals('DST-PORT,3478,REJECT'));
      expect(result.where((r) => r == 'DST-PORT,3478,REJECT'), hasLength(1));
      expect(result.indexOf('DST-PORT,3478,REJECT'), lessThan(result.indexOf('GEOIP,CN,DIRECT')));
      expect(result.last, equals('MATCH,PROXY'));
    });
  });
}
