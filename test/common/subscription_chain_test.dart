import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/common/subscription_chain.dart';

Map<String, dynamic> _chainedProfile() {
  return {
    'proxies': [
      {'name': 'Relay-01', 'type': 'vless', 'server': '1.1.1.1', 'port': 443},
      {'name': 'Relay-02', 'type': 'vless', 'server': '1.1.1.2', 'port': 443},
      {
        'name': 'US-Exit-01',
        'type': 'http',
        'server': '2.2.2.1',
        'port': 8080,
        'dialer-proxy': '前置-机场',
      },
      {
        'name': 'US-Exit-02',
        'type': 'http',
        'server': '2.2.2.2',
        'port': 8080,
        'dialer-proxy': '前置-机场',
      },
    ],
    'proxy-groups': [
      {
        'name': '前置-机场',
        'type': 'select',
        'proxies': ['Relay-01', 'Relay-02'],
      },
      {
        'name': '落地-US-ISP',
        'type': 'select',
        'proxies': ['US-Exit-01', 'US-Exit-02'],
      },
    ],
    'rules': [
      'DOMAIN-SUFFIX,google.com,前置-机场',
      'DOMAIN-SUFFIX,youtube.com,前置-机场',
      'DOMAIN-SUFFIX,github.com,前置-机场',
      'GEOSITE,cn,DIRECT',
      'MATCH,落地-US-ISP',
    ],
  };
}

void main() {
  group('analyzeSubscriptionTopology', () {
    test('discovers native entry->exit subscription chain and dual-exit rule split', () {
      final result = analyzeSubscriptionTopology(_chainedProfile());
      expect(result.isChainedSubscription, isTrue);
      expect(result.chains, hasLength(1));

      final chain = result.chains.single;
      expect(chain.entryGroupName, '前置-机场');
      expect(chain.exitGroupName, '落地-US-ISP');
      expect(chain.entryMemberCount, 2);
      expect(chain.exitMemberCount, 2);
      expect(chain.dialedExitCount, 2);
      expect(chain.exitRequiresDialer, isTrue);
      expect(chain.hasDualExitSplit, isTrue);
      expect(chain.dualExitRuleCount, 3);
      expect(result.primaryGroupName, '落地-US-ISP');
    });

    test('returns empty chains for standard flat subscription', () {
      final result = analyzeSubscriptionTopology({
        'proxies': [
          {'name': 'HK-1', 'type': 'ss', 'server': '1.1.1.1', 'port': 443},
          {'name': 'JP-1', 'type': 'ss', 'server': '1.1.1.2', 'port': 443},
        ],
        'proxy-groups': [
          {
            'name': 'Proxy',
            'type': 'select',
            'proxies': ['HK-1', 'JP-1', 'DIRECT'],
          },
        ],
        'rules': ['GEOSITE,cn,DIRECT', 'MATCH,Proxy'],
      });
      expect(result.isChainedSubscription, isFalse);
      expect(result.chains, isEmpty);
      expect(result.hasDualExitSplit, isFalse);
      expect(result.primaryGroupName, 'Proxy');
    });
  });
}
