import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/smart_routing.dart';

Map<String, dynamic> _chainedConfig() {
  return {
    'proxies': [
      {'name': 'Relay-01', 'type': 'vless', 'server': '1.1.1.1', 'port': 443},
      {
        'name': 'Exit-01',
        'type': 'http',
        'server': '2.2.2.1',
        'port': 8080,
        'dialer-proxy': '前置-机场',
      },
    ],
    'proxy-groups': [
      {
        'name': '前置-机场',
        'type': 'select',
        'proxies': ['Relay-01'],
      },
      {
        'name': '落地-US-ISP',
        'type': 'select',
        'proxies': ['Exit-01'],
      },
    ],
    'rules': [
      'DOMAIN-SUFFIX,google.com,前置-机场',
      'GEOSITE,cn,DIRECT',
      'MATCH,落地-US-ISP',
    ],
  };
}

void main() {
  group('routing manifest & SmartRouting compiler', () {
    test('loads bundled routing_manifest.json with official + 1 default + 2 runner-ups', () {
      final raw = File('assets/data/routing_manifest.json').readAsStringSync();
      final manifest = parseRoutingManifestJson(raw);
      expect(manifest.officialPacks.map((e) => e.id).toList(), [
        'quanclash-smart',
        'quanclash-pure-exit',
      ]);
      expect(manifest.communityPacks.map((e) => e.id).toList(), [
        'metacubex-mrs',
        'blackmatrix7-ios',
        'loyalsoldier-clash-rules',
      ]);
      expect(
        manifest.communityPacks.where((e) => e.tier == 'default').single.repo,
        'MetaCubeX/meta-rules-dat',
      );
    });

    test('pure-exit unifies all overseas traffic to exit group and bypasses loopback', () {
      final raw = File('assets/data/routing_manifest.json').readAsStringSync();
      final manifest = parseRoutingManifestJson(raw);
      final pure = manifest.officialPacks.firstWhere((e) => e.id == 'quanclash-pure-exit');

      final res = applySmartRouting(_chainedConfig(), pure);
      final rules = (res.config['rules'] as List).cast<String>();
      expect(rules.take(3), localLoopbackBypassRules);
      expect(rules.any((r) => r.contains('前置-机场')), isFalse);
      expect(rules.last, 'MATCH,落地-US-ISP');
    });

    test('smart pack binds AI to exit, media/TG to entry, and isolates Google', () {
      final raw = File('assets/data/routing_manifest.json').readAsStringSync();
      final manifest = parseRoutingManifestJson(raw);
      final smart = manifest.officialPacks.firstWhere((e) => e.id == 'quanclash-smart');

      final res = applySmartRouting(_chainedConfig(), smart);
      expect(res.resolvedTargetsByGroup['ai'], '落地-US-ISP');
      expect(res.resolvedTargetsByGroup['ops'], '落地-US-ISP');
      expect(res.resolvedTargetsByGroup['google'], '落地-US-ISP');
      expect(res.resolvedTargetsByGroup['media'], '前置-机场');
      expect(res.resolvedTargetsByGroup['telegram'], '前置-机场');
      expect(res.usedOfflineGeoFallback, greaterThan(0));
    });

    test('uses cached RULE-SET providers when local files exist', () {
      final pack = RoutingPack(
        id: 'test-rs',
        name: 'Test RS',
        source: RoutingPackSource.custom,
        groups: [
          const SmartRouteGroup(
            id: 'ai',
            name: '🤖 AI',
            defaultRole: RoutingRole.autoCleanExit,
            ruleSets: [
              RuleSetSpec(
                name: 'qc_ai',
                behavior: 'domain',
                format: 'mrs',
                url: 'https://example.com/ai.mrs',
              ),
            ],
            geoFallbackRules: ['GEOSITE,openai'],
          ),
        ],
      );
      final res = applySmartRouting(
        _chainedConfig(),
        pack,
        cachedRuleSetPaths: const {'qc_ai': '/tmp/qc_ai.mrs'},
      );
      expect(res.usedRemoteRuleSets, 1);
      expect(res.usedOfflineGeoFallback, 0);
      expect(
        (res.config['rules'] as List).contains('RULE-SET,qc_ai,🤖 AI'),
        isTrue,
      );
      expect((res.config['rule-providers'] as Map).containsKey('qc_ai'), isTrue);
    });

    test('discovers subscription rules and supports fork + GitHub text extraction', () {
      final discovered = discoverSubscriptionRoutingPack(
        profileId: 42,
        profileLabel: 'TestSub',
        rawConfig: _chainedConfig(),
      );
      expect(discovered, isNotNull);
      expect(discovered!.hasDualExitWarning, isTrue);
      expect(discovered.dualExitCount, 1);

      final forked = forkRoutingPack(discovered, newId: 'fork-1', customName: 'My Fork');
      expect(forked.isEditable, isTrue);
      expect(forked.parentPackId, discovered.id);

      final extracted = extractRulesFromText('''
        rules:
          - DOMAIN-SUFFIX,example.com,@exit_clean
          - 'GEOSITE,cn,DIRECT'
          - MATCH,@proxy
      ''');
      expect(extracted, [
        'DOMAIN-SUFFIX,example.com,@exit_clean',
        'GEOSITE,cn,DIRECT',
        'MATCH,@proxy',
      ]);

      // Ensure persistence round-trip works cleanly.
      final state = SmartRoutingState(activePackId: forked.id, customPacks: [forked]);
      final restored = SmartRoutingState.fromPersistedJson(
        jsonDecode(jsonEncode(state.toPersistedJson())) as Map<String, dynamic>,
      );
      expect(restored.activePackId, 'fork-1');
      expect(restored.customPacks.single.name, 'My Fork');
    });
  });
}
