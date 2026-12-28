import 'dart:convert';

import 'package:quanclash/common/dns_config.dart';
import 'package:quanclash/common/task.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _patchDns = Dns(
  nameserver: ['https://dns.example/dns-query'],
  nameserverPolicy: {
    '+.example.com': 'https://one.example/dns-query; tls://1.1.1.1',
    '+.internal': '10.0.0.1',
  },
  fallback: [],
  defaultNameserver: ['9.9.9.9'],
  proxyServerNameserver: ['tls://1.1.1.1'],
);

void main() {
  group('Effective DNS config', () {
    for (final profileDns in <Map?>[
      null,
      {},
      {
        'enable': false,
        'nameserver': ['system://'],
      },
    ]) {
      for (final overrideDns in [false, true]) {
        test(
          'uses patch without implicit system DNS: $profileDns/$overrideDns',
          () {
            final result = _buildDns(
              profileDns: profileDns,
              patchDns: _patchDns,
              overrideDns: overrideDns,
              appendSystemDns: false,
            );
            final dns = result.config;
            expect(result.errors, isEmpty);
            expect(dns['nameserver'], _patchDns.nameserver);
            expect(dns['enable'], true);
            expect(dns['fallback-filter'], isA<Map>());
            expect(dns['nameserver-policy'], {
              '+.example.com': [
                'https://one.example/dns-query',
                'tls://1.1.1.1',
              ],
              '+.internal': '10.0.0.1',
            });
          },
        );
      }
    }

    test('preserves enabled subscription DNS, including advanced fields', () {
      final profileDns = {
        'enable': true,
        'respect-rules': true,
        'nameserver': ['https://dns.example/dns-query#proxy-a'],
        'nameserver-policy': {
          '+.internal': ['system://'],
        },
        'proxy-server-nameserver': ['tls://1.1.1.1'],
        'proxy-server-nameserver-policy': {'node.example': 'tls://8.8.8.8'},
        'direct-nameserver': ['10.0.0.1'],
        'cache-max-size': 2048,
        'fake-ip-filter-mode': 'rule',
      };
      final before = jsonEncode(profileDns);
      final result = _buildDns(
        profileDns: profileDns,
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
      );
      final dns = result.config;
      expect(dns, profileDns);
      (dns['nameserver'] as List).add('tls://8.8.8.8');
      (dns['nameserver-policy']['+.internal'] as List).clear();
      expect(jsonEncode(profileDns), before);
    });

    test(
      'DNS override replaces subscription fields instead of merging policies',
      () {
        final dns = _buildDns(
          profileDns: {
            'enable': true,
            'nameserver': ['system://'],
            'nameserver-policy': {'+.example': 'system://'},
            'direct-nameserver': ['system://'],
          },
          patchDns: _patchDns.copyWith(respectRules: true),
          overrideDns: true,
          appendSystemDns: false,
        ).config;
        expect(dns['nameserver'], _patchDns.nameserver);
        expect(dns['respect-rules'], true);
        expect(dns['proxy-server-nameserver'], _patchDns.proxyServerNameserver);
        expect(dns.containsKey('direct-nameserver'), false);
        expect(dns['nameserver-policy'], isNot(contains('+.example')));
      },
    );

    for (final overrideDns in [false, true]) {
      test('system DNS is appended only on explicit opt-in: $overrideDns', () {
        final dns = _buildDns(
          profileDns: {
            'enable': true,
            'nameserver': ['tls://1.1.1.1'],
          },
          patchDns: _patchDns,
          overrideDns: overrideDns,
          appendSystemDns: true,
        ).config;
        expect(dns['nameserver'], [
          if (overrideDns) ..._patchDns.nameserver else 'tls://1.1.1.1',
          systemDnsNameserver,
        ]);
      });
    }

    for (final systemServer in [
      'system://',
      'system',
      'system://#proxy-a',
      'dhcp://system',
    ]) {
      test(
        'does not duplicate an explicit system DNS alias: $systemServer',
        () {
          final dns = _buildDns(
            profileDns: {
              'enable': true,
              'nameserver': ['tls://1.1.1.1', systemServer],
            },
            patchDns: _patchDns,
            overrideDns: false,
            appendSystemDns: true,
          ).config;
          expect(dns['nameserver'], ['tls://1.1.1.1', systemServer]);
        },
      );
    }

    test('keeps an explicit system server in custom patch DNS', () {
      final dns = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(nameserver: ['system://']),
        overrideDns: false,
        appendSystemDns: false,
      ).config;
      expect(dns['nameserver'], ['system://']);
    });

    test('keeps disabled patch DNS disabled without injecting resolvers', () {
      final dns = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(enable: false),
        overrideDns: false,
        appendSystemDns: false,
      ).config;
      expect(dns['enable'], false);
      expect(dns['nameserver'], _patchDns.nameserver);
    });

    test('repeated compilation cannot mutate the patch DNS lists', () {
      final original = jsonEncode(_patchDns);
      final first = _buildDns(
        profileDns: null,
        patchDns: _patchDns,
        overrideDns: true,
        appendSystemDns: true,
      ).config;
      final second = _buildDns(
        profileDns: null,
        patchDns: _patchDns,
        overrideDns: true,
        appendSystemDns: false,
      ).config;
      expect(first['nameserver'], contains('system://'));
      expect(second['nameserver'], isNot(contains('system://')));
      expect(jsonEncode(_patchDns), original);
    });
  });

  group('DNS safety modes', () {
    test(
      'proxy-only preserves spaces and Unicode in validated group names',
      () {
        for (final target in ['DNS Group', '\u4ee3\u7406']) {
          final result = buildEffectiveDnsConfig(
            profileDns: null,
            patchDns: _patchDns,
            overrideDns: true,
            appendSystemDns: false,
            safetyMode: DnsSafetyMode.proxyOnly,
            proxyTarget: target,
            proxyConfig: {
              ..._proxyConfig,
              'proxy-groups': [
                {
                  'name': target,
                  'type': 'select',
                  'proxies': ['node'],
                },
              ],
            },
          );
          expect(result.errors, isEmpty);
          final servers = result.config['nameserver'] as List;
          final server = servers.single as String;
          expect(Uri.decodeComponent(Uri.parse(server).fragment), target);
          final again = buildEffectiveDnsConfig(
            profileDns: result.config,
            patchDns: _patchDns,
            overrideDns: false,
            appendSystemDns: false,
            safetyMode: DnsSafetyMode.proxyOnly,
            proxyTarget: target,
            proxyConfig: {
              ..._proxyConfig,
              'proxy-groups': [
                {
                  'name': target,
                  'type': 'select',
                  'proxies': ['node'],
                },
              ],
            },
          );
          expect(again.errors, isEmpty);
          expect(again.config['nameserver'], [server]);
        }
      },
    );

    test('proxy-only refuses implicit bootstrap inheritance', () {
      final result = buildEffectiveDnsConfig(
        profileDns: {
          'enable': true,
          'nameserver': ['tls://8.8.8.8'],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
        proxyConfig: _proxyConfig,
      );
      expect(
        result.errors,
        containsAll([
          'dns-default-nameserver-missing',
          'dns-proxy-server-nameserver-missing',
        ]),
      );
    });

    test(
      'proxy-only accepts bracketed IPv6 without losing its proxy route',
      () {
        final result = _buildDns(
          profileDns: {
            'enable': true,
            'nameserver': [
              '2001:4860:4860::8888',
              'tls://[2606:4700:4700::1111]',
            ],
            'default-nameserver': ['2001:4860:4860::8888'],
            'proxy-server-nameserver': ['tls://[2606:4700:4700::1111]'],
          },
          patchDns: _patchDns,
          overrideDns: false,
          appendSystemDns: false,
          safetyMode: DnsSafetyMode.proxyOnly,
          proxyTarget: 'PROXY',
        );
        expect(result.errors, isEmpty);
        expect(result.config['nameserver'], [
          'udp://[2001:4860:4860::8888]#PROXY',
          'tls://[2606:4700:4700::1111]#PROXY',
        ]);
      },
    );

    test(
      'proxy-only rejects malformed, overlay and last-fragment bypasses',
      () {
        for (final server in [
          'tls://1.1.1.1#PROXY&DIRECT',
          'tls://1.1.1.1#PROXY&OtherGroup',
          'tls://1.1.1.1#%44IRECT',
          'tls://1.1.1.1#OtherGroup',
          'ts://overlay#PROXY',
          'et://overlay#PROXY',
          'tls://[invalid',
        ]) {
          final result = _buildDns(
            profileDns: {
              'enable': true,
              'nameserver': [server],
            },
            patchDns: _patchDns,
            overrideDns: false,
            appendSystemDns: false,
            safetyMode: DnsSafetyMode.proxyOnly,
            proxyTarget: 'PROXY',
          );
          expect(result.errors, isNotEmpty, reason: server);
        }
      },
    );

    test('proxy-only validates shapes instead of silently skipping fields', () {
      for (final fields in [
        {'nameserver': 'system'},
        {
          'nameserver-policy': {
            '+.internal': ['system'],
          },
        },
        {
          'fallback': [false],
        },
        {
          'direct-nameserver': ['system://'],
        },
        {
          'proxy-server-nameserver-policy': {'node.example': 'dhcp://Ethernet'},
        },
        {
          'proxy-server-nameserver': ['tls://1.1.1.1#PROXY'],
        },
      ]) {
        final result = _buildDns(
          profileDns: {
            'enable': true,
            'nameserver': ['tls://1.1.1.1'],
            ...fields,
          },
          patchDns: _patchDns,
          overrideDns: false,
          appendSystemDns: false,
          safetyMode: DnsSafetyMode.proxyOnly,
          proxyTarget: 'PROXY',
        );
        expect(result.errors, isNotEmpty, reason: '$fields');
      }
    });

    test('proxy-only rejects target-fragment injection', () {
      for (final target in [
        'PROXY&DIRECT',
        'PROXY#x',
        'PROXY=h3',
        'PROXY%20',
      ]) {
        final result = _buildDns(
          profileDns: null,
          patchDns: _patchDns,
          overrideDns: true,
          appendSystemDns: false,
          safetyMode: DnsSafetyMode.proxyOnly,
          proxyTarget: target,
        );
        expect(result.errors, contains('dns-proxy-target-invalid-fragment'));
      }
    });

    test('proxy-only pins ordinary resolvers and keeps bootstrap direct', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(
          nameserverPolicy: {
            '+.example.com': 'https://one.example/dns-query',
            '+.blocked': 'rcode://success',
          },
          proxyServerNameserver: ['tls://1.1.1.1'],
        ),
        overrideDns: true,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver'], [
        'https://dns.example/dns-query#PROXY',
      ]);
      expect(result.config['nameserver-policy'], {
        '+.example.com': ['https://one.example/dns-query#PROXY'],
        '+.blocked': ['rcode://success'],
      });
      expect(result.config['proxy-server-nameserver'], ['tls://1.1.1.1']);
      expect(result.warnings, isNot(contains('dns-direct-nameserver-present')));
    });

    test('proxy-only keeps the validated explicit proxy fragment', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': ['tls://8.8.8.8#PROXY', '1.1.1.1'],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver'], [
        'tls://8.8.8.8#PROXY',
        'udp://1.1.1.1#PROXY',
      ]);
    });

    test('proxy-only rejects a direct fragment', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': ['tls://8.8.8.8#DIRECT'],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, contains('dns-nameserver-direct-path'));
    });

    test('proxy-only keeps resolver parameters when adding a target', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': [
            'https://dns.example/dns-query#&h3=true',
            'https://other.example/dns-query#PROXY&h3=true',
          ],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver'], [
        'https://dns.example/dns-query#PROXY&h3=true',
        'https://other.example/dns-query#PROXY&h3=true',
      ]);
    });

    test('proxy-only rejects an appended system resolver', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: true,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, contains('dns-nameserver-system-resolver'));
      expect(result.warnings, contains('dns-system-dns-appended'));
    });

    test('proxy-only rejects respect-rules', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(respectRules: true),
        overrideDns: true,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, contains('dns-respect-rules-not-strict'));
    });

    test('proxy-only requires a proxy target', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns,
        overrideDns: true,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
      );
      expect(result.errors, contains('dns-proxy-target-required'));
      expect(result.config['nameserver'], _patchDns.nameserver);
    });

    test('proxy-only rejects reserved proxy targets', () {
      for (final target in ['DIRECT', 'reject', 'Compatible']) {
        final result = _buildDns(
          profileDns: null,
          patchDns: _patchDns,
          overrideDns: true,
          appendSystemDns: false,
          safetyMode: DnsSafetyMode.proxyOnly,
          proxyTarget: target,
        );
        expect(
          result.errors,
          contains('dns-proxy-target-reserved'),
          reason: target,
        );
      }
    });

    test('proxy-only rejects a bootstrap policy without a resolver', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': ['tls://8.8.8.8'],
          'default-nameserver': ['223.5.5.5'],
          'proxy-server-nameserver': [],
          'proxy-server-nameserver-policy': {'node.example': 'tls://1.1.1.1'},
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, contains('dns-proxy-server-nameserver-missing'));
    });

    test('proxy-only rejects a non-IP bootstrap host', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(
          proxyServerNameserver: ['https://doh.pub/dns-query'],
        ),
        overrideDns: true,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(
        result.errors,
        contains('dns-proxy-server-nameserver-not-ip-literal'),
      );
    });

    test('proxy-only rejects a system bootstrap resolver', () {
      final result = _buildDns(
        profileDns: null,
        patchDns: _patchDns.copyWith(
          proxyServerNameserver: ['system://'],
          defaultNameserver: ['223.5.5.5'],
        ),
        overrideDns: true,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(
        result.errors,
        contains('dns-proxy-server-nameserver-invalid-bootstrap'),
      );
    });

    test('compatible and custom never rewrite resolvers', () {
      for (final mode in [DnsSafetyMode.compatible, DnsSafetyMode.custom]) {
        final result = _buildDns(
          profileDns: {
            'enable': true,
            'nameserver': ['system://', 'tls://8.8.8.8'],
          },
          patchDns: _patchDns,
          overrideDns: false,
          appendSystemDns: false,
          safetyMode: mode,
          proxyTarget: 'PROXY',
        );
        expect(result.errors, isEmpty, reason: '$mode');
        expect(result.config['nameserver'], [
          'system://',
          'tls://8.8.8.8',
        ], reason: '$mode');
      }
    });

    test('proxy-only pins direct-traffic resolvers as well', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': ['tls://8.8.8.8'],
          'direct-nameserver': ['10.0.0.1'],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, isEmpty);
      expect(result.config['direct-nameserver'], ['udp://10.0.0.1#PROXY']);
    });
  });

  group('Generated profile YAML', () {
    test('proxy-only mode pins resolvers in the generated profile', () async {
      final result = await makeRealProfileTask(
        MakeRealProfileState(
          profilesPath: '/profiles',
          profileId: 1,
          rawConfig: {
            ..._proxyConfig,
            'rules': ['MATCH,DIRECT'],
          },
          realPatchConfig: PatchClashConfig(
            dns: _patchDns.copyWith(proxyServerNameserver: ['tls://1.1.1.1']),
          ),
          overrideDns: true,
          appendSystemDns: false,
          dnsSafetyMode: DnsSafetyMode.proxyOnly,
          dnsProxyTarget: 'PROXY',
          proxyGroups: [],
          rules: [],
          addedRules: [],
          defaultUA: 'QuanClash-Test',
        ),
      );
      expect(result.dnsErrors, isEmpty);
      final config = loadYaml(result.yaml) as YamlMap;
      final dns = config['dns'] as YamlMap;
      expect(dns['nameserver'], ['https://dns.example/dns-query#PROXY']);
    });

    test('proxy-only failure returns blocking errors', () async {
      final result = await makeRealProfileTask(
        MakeRealProfileState(
          profilesPath: '/profiles',
          profileId: 1,
          rawConfig: {
            ..._proxyConfig,
            'rules': ['MATCH,DIRECT'],
          },
          realPatchConfig: PatchClashConfig(
            dns: _patchDns.copyWith(proxyServerNameserver: ['tls://1.1.1.1']),
          ),
          overrideDns: true,
          appendSystemDns: false,
          dnsSafetyMode: DnsSafetyMode.proxyOnly,
          proxyGroups: [],
          rules: [],
          addedRules: [],
          defaultUA: 'QuanClash-Test',
        ),
      );
      expect(result.dnsErrors, contains('dns-proxy-target-required'));
      expect(result.yaml, isEmpty);
      expect(result.md5, isEmpty);
    });

    test('target validation uses custom groups about to be applied', () async {
      final result = await makeRealProfileTask(
        const MakeRealProfileState(
          profilesPath: '/profiles',
          profileId: 1,
          rawConfig: {
            ..._proxyConfig,
            'rules': ['MATCH,DIRECT'],
          },
          realPatchConfig: PatchClashConfig(dns: _patchDns),
          overrideDns: true,
          appendSystemDns: false,
          dnsSafetyMode: DnsSafetyMode.proxyOnly,
          dnsProxyTarget: 'PROXY',
          proxyGroups: [
            ProxyGroup(
              id: 1,
              name: 'PROXY',
              type: GroupType.Selector,
              proxies: ['DIRECT'],
            ),
          ],
          rules: [],
          addedRules: [],
          defaultUA: 'QuanClash-Test',
        ),
      );
      expect(result.dnsErrors, contains('dns-proxy-target-not-proxy'));
      expect(result.yaml, isEmpty);
    });

    for (final tunEnabled in [false, true]) {
      for (final appendSystemDns in [false, true]) {
        test(
          'preserves DNS and TUN settings: $tunEnabled/$appendSystemDns',
          () async {
            final result = await makeRealProfileTask(
              MakeRealProfileState(
                profilesPath: '/profiles',
                profileId: 1,
                rawConfig: {
                  ..._proxyConfig,
                  'rules': ['MATCH,DIRECT'],
                },
                realPatchConfig: PatchClashConfig(
                  dns: _patchDns.copyWith(respectRules: true),
                  tun: Tun(enable: tunEnabled, autoRoute: tunEnabled),
                ),
                overrideDns: false,
                appendSystemDns: appendSystemDns,
                proxyGroups: [],
                rules: [],
                addedRules: [],
                defaultUA: 'QuanClash-Test',
              ),
            );
            final config = loadYaml(result.yaml) as YamlMap;
            final dns = config['dns'] as YamlMap;
            expect(dns['nameserver'], [
              ..._patchDns.nameserver,
              if (appendSystemDns) systemDnsNameserver,
            ]);
            expect(dns['respect-rules'], true);
            expect(
              dns['proxy-server-nameserver'],
              _patchDns.proxyServerNameserver,
            );
            expect(config['tun']['enable'], tunEnabled);
            expect(config['tun']['auto-route'], tunEnabled);
            expect(config['tun']['dns-hijack'], ['any:53']);
            expect(dns['fallback-filter'], isA<YamlMap>());
            expect(result.md5, isNotEmpty);
            expect(result.dnsErrors, isEmpty);
          },
        );
      }
    }
  });

  group('DNS bootstrap repair', () {
    test('drops system and non-literal resolvers', () {
      final dns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['system', '223.5.5.5', 'doh.pub', '2400:3200::1'],
        'nameserver': ['https://doh.pub/dns-query'],
      });
      expect(dns['default-nameserver'], ['223.5.5.5', '2400:3200::1']);
      expect(dns['proxy-server-nameserver'], ['223.5.5.5']);
    });

    test('returns the same map when nothing needs repair', () {
      final dns = <String, dynamic>{
        'enable': true,
        'default-nameserver': ['223.5.5.5'],
        'proxy-server-nameserver': ['1.1.1.1'],
      };
      expect(identical(repairDnsBootstrap(dns), dns), isTrue);
    });

    test('prefers an encrypted IP resolver as bootstrap', () {
      final dns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['system', '180.76.76.76'],
        'nameserver': [
          'https://doh.pub/dns-query',
          'https://223.5.5.5/dns-query#skip-cert-verify=true',
        ],
      });
      expect(dns['proxy-server-nameserver'], [
        'https://223.5.5.5/dns-query#skip-cert-verify=true',
      ]);
    });

    test('never uses a proxy-pinned resolver as bootstrap', () {
      final dns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['180.76.76.76'],
        'nameserver': ['https://223.5.5.5/dns-query#node'],
      });
      expect(dns['proxy-server-nameserver'], ['180.76.76.76']);
    });

    test('never uses an IPv6 resolver as bootstrap', () {
      final dns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['180.76.76.76'],
        'nameserver': ['https://[2400:3200::1]/dns-query'],
      });
      expect(dns['proxy-server-nameserver'], ['180.76.76.76']);
    });

    test('derives a provider policy for proxy server lookups', () {
      final dns = repairDnsBootstrap(
        {
          'enable': true,
          'default-nameserver': ['system', '223.5.5.5'],
          'nameserver-policy': {
            '+.example.com': [
              'https://108.62.161.127:2096/dns-query/token'
                  '#skip-cert-verify=true',
              'https://api-d.dohcore.com/dns-query/token',
            ],
            '+.unrelated.com': ['https://1.1.1.1/dns-query'],
          },
        },
        proxyServers: ['42tw.example.com', '5hk.example.com'],
      );
      expect(dns['proxy-server-nameserver'], ['223.5.5.5']);
      expect(dns['proxy-server-nameserver-policy'], {
        '+.example.com': [
          'https://108.62.161.127:2096/dns-query/token'
              '#skip-cert-verify=true',
        ],
      });
    });

    test('derives for proxy providers when servers are unknown', () {
      final dns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['223.5.5.5'],
        'nameserver-policy': {
          '+.example.com': ['https://108.62.161.127:2096/dns-query/token'],
          'geosite:cn': ['223.5.5.5'],
        },
      });
      expect(dns['proxy-server-nameserver-policy'], {
        '+.example.com': ['https://108.62.161.127:2096/dns-query/token'],
      });
    });

    test('keeps an existing proxy-server policy', () {
      final policy = {
        '+.example.com': ['https://108.62.161.127:2096/dns-query/token'],
      };
      final dns = repairDnsBootstrap(
        {
          'enable': true,
          'default-nameserver': ['223.5.5.5'],
          'proxy-server-nameserver': ['1.1.1.1'],
          'proxy-server-nameserver-policy': policy,
          'nameserver-policy': {
            '+.example.com': ['https://9.9.9.9/dns-query'],
          },
        },
        proxyServers: ['42tw.example.com'],
      );
      expect(dns['proxy-server-nameserver-policy'], policy);
    });

    test('a provider policy survives strict pinning unpinned', () {
      final profileDns = repairDnsBootstrap(
        {
          'enable': true,
          'default-nameserver': ['system', '223.5.5.5'],
          'nameserver': ['https://doh.pub/dns-query'],
          'nameserver-policy': {
            '+.example.com': ['https://108.62.161.127:2096/dns-query/token'],
          },
        },
        proxyServers: ['node.example.com'],
      );
      final result = buildEffectiveDnsConfig(
        profileDns: profileDns,
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'node',
        proxyConfig: _proxyConfig,
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver-policy'], {
        '+.example.com': [
          'https://108.62.161.127:2096/dns-query/token#node',
        ],
      });
      expect(result.config['proxy-server-nameserver-policy'], {
        '+.example.com': [
          'https://108.62.161.127:2096/dns-query/token',
        ],
      });
    });

    test('a repaired subscription config can be pinned strictly', () {
      final profileDns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['system', '223.5.5.5'],
        'nameserver': [
          'https://cloudflare-dns.com/dns-query#skip-cert-verify=true',
        ],
      });
      final result = buildEffectiveDnsConfig(
        profileDns: profileDns,
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'node',
        proxyConfig: _proxyConfig,
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver'], [
        'https://cloudflare-dns.com/dns-query#node&skip-cert-verify=true',
      ]);
    });
  });

  group('Domestic DNS leak prevention in proxy-only mode', () {
    test('identifies known mainland China public DNS resolvers', () {
      for (final domestic in [
        'https://doh.pub/dns-query',
        'https://sm2.doh.pub/dns-query#node',
        'https://dns.alidns.com:443/dns-query',
        'tls://dns.alidns.com./dns-query',
        'https://doh.360.cn/dns-query',
        '223.5.5.5',
        'https://223.5.5.5/dns-query#skip-cert-verify=true',
        '119.29.29.29',
        'https://1.12.12.12/dns-query',
        '114.114.114.114',
        '180.76.76.76',
        '180.184.1.1',
        '1.2.4.8',
        '2400:3200::1',
        'https://[2400:3200:0:0:0:0:0:1]/dns-query',
        '2402:4e00::',
      ]) {
        expect(isDomesticPublicDnsResolver(domestic), isTrue, reason: domestic);
      }

      for (final nonDomestic in [
        '1.1.1.1',
        'tls://8.8.4.4#PROXY',
        'https://cloudflare-dns.com/dns-query',
        'https://dns.google/dns-query',
        'https://notalidns.com/dns-query',
        '10.0.0.1',
        'https://108.62.161.127:2096/dns-query/token',
        'rcode://success',
        'system://',
      ]) {
        expect(
          isDomesticPublicDnsResolver(nonDomestic),
          isFalse,
          reason: nonDomestic,
        );
      }
    });

    test('default patch DNS promotes overseas fallback in proxy-only mode', () {
      final defaultDns = const Dns().copyWith(
        proxyServerNameserver: ['223.5.5.5'],
      );
      final result = buildEffectiveDnsConfig(
        profileDns: null,
        patchDns: defaultDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
        proxyConfig: _proxyConfig,
      );
      expect(result.errors, isEmpty);
      expect(result.warnings, contains('dns-domestic-resolvers-replaced'));
      expect(result.config['nameserver'], [
        'tls://8.8.4.4#PROXY',
        'tls://1.1.1.1#PROXY',
      ]);
      expect(result.config.containsKey('fallback'), isFalse);
      expect(result.config['nameserver-policy'], {
        '+.internal.crop.com': ['udp://10.0.0.1#PROXY'],
      });
      expect(result.config['default-nameserver'], ['223.5.5.5']);
      expect(result.config['proxy-server-nameserver'], ['223.5.5.5']);

      final again = buildEffectiveDnsConfig(
        profileDns: result.config,
        patchDns: defaultDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
        proxyConfig: _proxyConfig,
      );
      expect(again.errors, isEmpty);
      expect(again.config['nameserver'], result.config['nameserver']);
      expect(
        again.config['nameserver-policy'],
        result.config['nameserver-policy'],
      );
    });

    test('mixed subscription nameservers keep only non-domestic resolvers', () {
      final profileDns = repairDnsBootstrap({
        'enable': true,
        'default-nameserver': ['system', '223.5.5.5'],
        'nameserver': [
          'https://doh.pub/dns-query',
          'https://cloudflare-dns.com/dns-query#skip-cert-verify=true',
          'https://223.5.5.5/dns-query#skip-cert-verify=true',
        ],
        'fallback': ['https://dns.alidns.com/dns-query', 'tls://9.9.9.9'],
      });
      final result = buildEffectiveDnsConfig(
        profileDns: profileDns,
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'node',
        proxyConfig: _proxyConfig,
      );
      expect(result.errors, isEmpty);
      expect(result.warnings, contains('dns-domestic-resolvers-replaced'));
      expect(result.config['nameserver'], [
        'https://cloudflare-dns.com/dns-query#node&skip-cert-verify=true',
      ]);
      expect(result.config['fallback'], ['tls://9.9.9.9#node']);
      expect(result.config['proxy-server-nameserver'], [
        'https://223.5.5.5/dns-query#skip-cert-verify=true',
      ]);
    });

    test(
      'domestic-only subscription falls back to overseas IP-literal DoH',
      () {
        final profileDns = repairDnsBootstrap({
          'enable': true,
          'default-nameserver': ['system', '223.5.5.5'],
          'nameserver': [
            'https://doh.pub/dns-query',
            'https://dns.alidns.com/dns-query',
          ],
          'fallback': ['https://223.5.5.5/dns-query'],
          'direct-nameserver': ['119.29.29.29'],
          'nameserver-policy': {
            'geosite:cn': ['https://doh.pub/dns-query'],
            '+.blocked': ['rcode://success'],
          },
        });
        final result = buildEffectiveDnsConfig(
          profileDns: profileDns,
          patchDns: _patchDns,
          overrideDns: false,
          appendSystemDns: false,
          safetyMode: DnsSafetyMode.proxyOnly,
          proxyTarget: 'node',
          proxyConfig: _proxyConfig,
        );
        expect(result.errors, isEmpty);
        expect(result.warnings, contains('dns-domestic-resolvers-replaced'));
        expect(result.config['nameserver'], [
          'https://1.1.1.1/dns-query#node',
          'https://8.8.8.8/dns-query#node',
        ]);
        expect(result.config.containsKey('fallback'), isFalse);
        expect(result.config.containsKey('direct-nameserver'), isFalse);
        expect(result.config['nameserver-policy'], {
          '+.blocked': ['rcode://success'],
        });
        expect(result.config['default-nameserver'], ['223.5.5.5']);
        expect(result.config['proxy-server-nameserver'], [
          'https://223.5.5.5/dns-query',
        ]);
      },
    );

    test('still rejects invalid domestic resolver fragments before filtering', () {
      final result = _buildDns(
        profileDns: {
          'enable': true,
          'nameserver': ['https://doh.pub/dns-query#DIRECT'],
        },
        patchDns: _patchDns,
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.proxyOnly,
        proxyTarget: 'PROXY',
      );
      expect(result.errors, contains('dns-nameserver-direct-path'));
    });

    test('compatible mode keeps domestic resolvers untouched', () {
      final result = buildEffectiveDnsConfig(
        profileDns: null,
        patchDns: const Dns(),
        overrideDns: false,
        appendSystemDns: false,
        safetyMode: DnsSafetyMode.compatible,
        proxyTarget: 'PROXY',
        proxyConfig: _proxyConfig,
      );
      expect(result.errors, isEmpty);
      expect(result.config['nameserver'], [
        'https://doh.pub/dns-query',
        'https://dns.alidns.com/dns-query',
      ]);
      expect(
        result.warnings,
        isNot(contains('dns-domestic-resolvers-replaced')),
      );
    });
  });
}

const _proxyConfig = {
  'proxies': [
    {'name': 'node', 'type': 'socks5', 'server': '127.0.0.1', 'port': 1080},
  ],
  'proxy-groups': [
    {
      'name': 'PROXY',
      'type': 'select',
      'proxies': ['node'],
    },
  ],
};

EffectiveDnsConfig _buildDns({
  required Map? profileDns,
  required Dns patchDns,
  required bool overrideDns,
  required bool appendSystemDns,
  DnsSafetyMode safetyMode = DnsSafetyMode.compatible,
  String proxyTarget = '',
}) {
  return buildEffectiveDnsConfig(
    profileDns: profileDns == null || safetyMode != DnsSafetyMode.proxyOnly
        ? profileDns
        : {
            'default-nameserver': ['9.9.9.9'],
            'proxy-server-nameserver': ['tls://1.1.1.1'],
            ...profileDns,
          },
    patchDns: patchDns,
    overrideDns: overrideDns,
    appendSystemDns: appendSystemDns,
    safetyMode: safetyMode,
    proxyTarget: proxyTarget,
    proxyConfig: _proxyConfig,
  );
}
