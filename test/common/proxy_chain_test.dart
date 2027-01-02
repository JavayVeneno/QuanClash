import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/dns_proxy_target.dart';
import 'package:quanclash/common/proxy_chain.dart';
import 'package:quanclash/models/proxy_chain.dart';

Map<String, dynamic> _baseConfig() {
  return {
    'proxies': [
      {
        'name': 'HK-01',
        'type': 'vless',
        'server': '1.1.1.1',
        'port': 443,
        'udp': true,
      },
      {
        'name': 'HK-02',
        'type': 'vless',
        'server': '1.1.1.2',
        'port': 443,
        'udp': true,
      },
      {
        'name': 'JP-NoUdp',
        'type': 'trojan',
        'server': '1.1.1.3',
        'port': 443,
        'udp': false,
      },
      {
        'name': 'US-Res-A',
        'type': 'ss',
        'server': '2.2.2.1',
        'port': 8388,
        'udp': true,
      },
      {
        'name': 'US-Res-B',
        'type': 'hysteria2',
        'server': '2.2.2.2',
        'port': 443,
      },
      {
        'name': 'DE-Dialed',
        'type': 'vless',
        'server': '3.3.3.1',
        'port': 443,
        'dialer-proxy': 'HK-01',
      },
    ],
    'proxy-groups': [
      {
        'name': 'Proxy',
        'type': 'select',
        'proxies': ['HK-01', 'HK-02'],
      },
    ],
    'rules': ['MATCH,Proxy'],
  };
}

void main() {
  group('applyProxyChains', () {
    test('generates static entry group and cloned exit group', () {
      const chain = ProxyChain(
        id: 1,
        profileId: 10,
        name: 'USHome',
        entry: ChainHop(
          type: ChainGroupType.urlTest,
          members: ['HK-01', 'HK-02'],
          tolerance: 40,
          interval: 180,
        ),
        exit: ChainHop(
          type: ChainGroupType.fallback,
          members: ['US-Res-A', 'US-Res-B'],
        ),
      );

      final result = applyProxyChains(_baseConfig(), [chain]);
      expect(result.hasErrors, isFalse);
      expect(result.activeChainGroupNames, ['USHome']);
      expect(result.matchSelectGroupName, 'Proxy');

      final proxies = (result.config['proxies'] as List)
          .cast<Map<String, dynamic>>();
      final exitCopyA = proxies.firstWhere(
        (p) => p['name'] == 'USHome / US-Res-A',
      );
      expect(exitCopyA['dialer-proxy'], 'USHome · 入口');
      expect(exitCopyA['server'], '2.2.2.1');

      final groups = (result.config['proxy-groups'] as List)
          .cast<Map<String, dynamic>>();
      final entryGroup = groups.firstWhere((g) => g['name'] == 'USHome · 入口');
      expect(entryGroup['type'], 'url-test');
      expect(entryGroup['hidden'], isTrue);
      expect(entryGroup['tolerance'], 40);
      expect(entryGroup['interval'], 180);
      expect(entryGroup['proxies'], ['HK-01', 'HK-02']);
      expect(entryGroup.containsKey('use'), isFalse);
      expect(entryGroup.containsKey('filter'), isFalse);
      expect(entryGroup.containsKey('include-all'), isFalse);

      final exitGroup = groups.firstWhere((g) => g['name'] == 'USHome');
      expect(exitGroup['type'], 'fallback');
      expect(exitGroup['proxies'], ['USHome / US-Res-A', 'USHome / US-Res-B']);

      final aggGroup = groups.firstWhere(
        (g) => g['name'] == chainAggregateGroupName,
      );
      expect(aggGroup['type'], 'select');
      expect(aggGroup['proxies'], ['USHome']);

      final matchGroup = groups.firstWhere((g) => g['name'] == 'Proxy');
      expect((matchGroup['proxies'] as List).first, 'USHome');

      // Strict DNS proxy target validation must accept the generated chain!
      final dnsErrors = validateDnsProxyTarget(result.config, 'USHome');
      expect(dnsErrors, isEmpty);

      // resolveActiveProxyChain matches both chain group name and cloned exit name.
      expect(
        resolveActiveProxyChain(
          [chain],
          proxyName: 'USHome / US-Res-A',
        )?.id,
        1,
      );
      expect(
        resolveActiveProxyChain(
          [chain],
          proxyName: 'HK-01',
        ),
        isNull,
      );
    });

    test('degrades single-node entry and single-node exit without extra groups', () {
      const chain = ProxyChain(
        id: 2,
        profileId: 10,
        name: 'JPOne',
        entry: ChainHop(members: ['HK-01']),
        exit: ChainHop(members: ['US-Res-A']),
      );

      final result = applyProxyChains(_baseConfig(), [chain]);
      expect(result.hasErrors, isFalse);

      final proxies = (result.config['proxies'] as List)
          .cast<Map<String, dynamic>>();
      final exitCopy = proxies.firstWhere((p) => p['name'] == 'JPOne');
      expect(exitCopy['dialer-proxy'], 'HK-01');

      final groups = (result.config['proxy-groups'] as List)
          .cast<Map<String, dynamic>>();
      expect(groups.any((g) => g['name'] == 'JPOne · 入口'), isFalse);
      expect(groups.any((g) => g['name'] == 'JPOne'), isFalse);

      expect(validateDnsProxyTarget(result.config, 'JPOne'), isEmpty);
    });

    test('rejects DIRECT, missing nodes, and same node both sides', () {
      const directChain = ProxyChain(
        id: 3,
        profileId: 10,
        name: 'BadDirect',
        entry: ChainHop(members: ['DIRECT']),
        exit: ChainHop(members: ['US-Res-A']),
      );
      const bothSidesChain = ProxyChain(
        id: 4,
        profileId: 10,
        name: 'BadBoth',
        entry: ChainHop(members: ['HK-01']),
        exit: ChainHop(members: ['HK-01']),
      );
      const missingChain = ProxyChain(
        id: 5,
        profileId: 10,
        name: 'BadMissing',
        entry: ChainHop(members: ['HK-01']),
        exit: ChainHop(members: ['DoesNotExist']),
      );

      final result = applyProxyChains(_baseConfig(), [
        directChain,
        bothSidesChain,
        missingChain,
      ]);

      expect(result.activeChainGroupNames, isEmpty);
      expect(
        result.issuesByChainId[3]!.map((i) => i.code),
        contains(ChainIssueCode.builtinMember),
      );
      expect(
        result.issuesByChainId[4]!.map((i) => i.code),
        contains(ChainIssueCode.nodeBothSides),
      );
      expect(
        result.issuesByChainId[5]!.map((i) => i.code),
        contains(ChainIssueCode.missingNode),
      );
    });

    test(
      'overrides existing exit dialer-proxy on cloned node with non-blocking warning',
      () {
        const dialerChain = ProxyChain(
          id: 6,
          profileId: 10,
          name: 'OverrideDialer',
          entry: ChainHop(members: ['HK-02']),
          exit: ChainHop(members: ['DE-Dialed']),
        );

        final result = applyProxyChains(_baseConfig(), [dialerChain]);
        expect(result.hasErrors, isFalse);
        expect(result.activeChainGroupNames, ['OverrideDialer']);
        expect(
          result.issuesByChainId[6]!.any(
            (i) => i.isWarning && i.code == ChainIssueCode.exitHasDialer,
          ),
          isTrue,
        );

        final proxies = (result.config['proxies'] as List)
            .cast<Map<String, dynamic>>();
        final original = proxies.firstWhere((p) => p['name'] == 'DE-Dialed');
        final cloned = proxies.firstWhere((p) => p['name'] == 'OverrideDialer');
        expect(original['dialer-proxy'], 'HK-01');
        expect(cloned['dialer-proxy'], 'HK-02');
        expect(cloned['server'], '3.3.3.1');
        expect(validateDnsProxyTarget(result.config, 'OverrideDialer'), isEmpty);
      },
    );

    test(
      'strips original dialer-proxy on direct-fallback clone and avoids group cycles',
      () {
        final cfg = _baseConfig();
        (cfg['proxies'] as List).add({
          'name': 'ISP-Exit',
          'type': 'http',
          'server': '51.241.83.124',
          'port': 10000,
          'dialer-proxy': 'Front-Group',
        });
        (cfg['proxies'] as List).add({
          'name': 'Entry-Dialed',
          'type': 'vless',
          'server': '1.1.1.9',
          'port': 443,
          'dialer-proxy': 'Front-Group',
        });
        (cfg['proxy-groups'] as List).add({
          'name': 'Front-Group',
          'type': 'select',
          'proxies': ['HK-01', 'HK-02'],
        });

        const fallbackChain = ProxyChain(
          id: 11,
          profileId: 10,
          name: 'ISP-DirectFallback',
          entry: ChainHop(members: ['HK-02']),
          exit: ChainHop(members: ['ISP-Exit']),
          failurePolicy: ChainFailurePolicy.directFallback,
        );
        const upstreamEntryChain = ProxyChain(
          id: 12,
          profileId: 10,
          name: 'EntryViaFront',
          entry: ChainHop(members: ['Entry-Dialed']),
          exit: ChainHop(members: ['ISP-Exit']),
        );

        final result = applyProxyChains(cfg, [
          fallbackChain,
          upstreamEntryChain,
        ]);
        expect(result.hasErrors, isFalse);
        expect(result.activeChainGroupNames, [
          'ISP-DirectFallback',
          'EntryViaFront',
        ]);

        final proxies = (result.config['proxies'] as List)
            .cast<Map<String, dynamic>>();
        final directCopy = proxies.firstWhere(
          (p) => p['name'] == 'ISP-DirectFallback / ISP-Exit · 直连',
        );
        expect(directCopy.containsKey('dialer-proxy'), isFalse);

        final groups = (result.config['proxy-groups'] as List)
            .cast<Map<String, dynamic>>();
        final fallbackGroup = groups.firstWhere(
          (g) => g['name'] == 'ISP-DirectFallback',
        );
        expect(fallbackGroup['proxies'], [
          'ISP-DirectFallback / ISP-Exit',
          'ISP-DirectFallback / ISP-Exit · 直连',
        ]);

        final frontGroup = groups.firstWhere((g) => g['name'] == 'Front-Group');
        expect(frontGroup['proxies'], isNot(contains('ISP-DirectFallback')));
        expect(frontGroup['proxies'], isNot(contains('EntryViaFront')));
        final mainProxyGroup = groups.firstWhere((g) => g['name'] == 'Proxy');
        expect(mainProxyGroup['proxies'], contains('ISP-DirectFallback'));
        expect(mainProxyGroup['proxies'], contains('EntryViaFront'));

        expect(
          validateDnsProxyTarget(result.config, 'ISP-DirectFallback'),
          isEmpty,
        );
        expect(
          validateDnsProxyTarget(result.config, 'EntryViaFront'),
          isEmpty,
        );
        expect(
          resolveActiveProxyChain(
            [fallbackChain],
            proxyName: 'ISP-DirectFallback / ISP-Exit · 直连',
          )?.id,
          11,
        );
      },
    );

    test('emits non-blocking warning for QUIC exit with non-UDP entry', () {
      const chain = ProxyChain(
        id: 7,
        profileId: 10,
        name: 'QuicWarn',
        entry: ChainHop(members: ['JP-NoUdp']),
        exit: ChainHop(members: ['US-Res-B']),
      );

      final result = applyProxyChains(_baseConfig(), [chain]);
      expect(result.hasErrors, isFalse);
      expect(result.activeChainGroupNames, ['QuicWarn']);
      expect(
        result.issues.any(
          (i) => i.isWarning && i.code == ChainIssueCode.udpQuicMismatch,
        ),
        isTrue,
      );
    });

    test('rejects provider source under strictDns and respects chainsEnabled=false', () {
      const providerChain = ProxyChain(
        id: 8,
        profileId: 10,
        name: 'SubChain',
        entry: ChainHop(members: ['HK-01']),
        exit: ChainHop(members: ['US-Res-A']),
        sourceType: ChainSourceType.provider,
      );

      final strictRes = applyProxyChains(
        _baseConfig(),
        [providerChain],
        strictDns: true,
      );
      expect(strictRes.hasErrors, isTrue);
      expect(
        strictRes.issues.map((i) => i.code),
        contains(ChainIssueCode.providerNodeStrict),
      );

      final disabledRes = applyProxyChains(
        _baseConfig(),
        [
          const ProxyChain(
            id: 9,
            profileId: 10,
            name: 'Off',
            entry: ChainHop(members: ['HK-01']),
            exit: ChainHop(members: ['US-Res-A']),
          ),
        ],
        chainsEnabled: false,
      );
      expect(disabledRes.activeChainGroupNames, isEmpty);
      expect(disabledRes.issues, isEmpty);
    });

    test('rejects urlTest on exit group', () {
      const chain = ProxyChain(
        id: 10,
        profileId: 10,
        name: 'BadExitType',
        entry: ChainHop(members: ['HK-01']),
        exit: ChainHop(
          type: ChainGroupType.urlTest,
          members: ['US-Res-A', 'US-Res-B'],
        ),
      );
      final result = applyProxyChains(_baseConfig(), [chain]);
      expect(result.hasErrors, isTrue);
      expect(
        result.issues.map((i) => i.code),
        contains(ChainIssueCode.invalidExitType),
      );
    });

    test('nodeSupportsUdp treats UDP-native protocols as UDP-capable even if udp is false', () {
      expect(nodeSupportsUdp({'type': 'hysteria2', 'udp': false}), isTrue);
      expect(nodeSupportsUdp({'type': 'tuic', 'udp': false}), isTrue);
      expect(nodeSupportsUdp({'type': 'wireguard', 'udp': false}), isTrue);
      expect(nodeSupportsUdp({'type': 'trojan', 'udp': false}), isFalse);
      expect(nodeSupportsUdp({'type': 'ss', 'udp': true}), isTrue);
    });
  });
}
