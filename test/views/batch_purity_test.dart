import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quanclash/core/node_quality.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/views/proxies/common.dart';

NodeQualityResult _purityResult({
  required String name,
  required DateTime sampledAt,
  String status = 'ok',
  String? reason,
  int? riskScore = 15,
  bool includeNetwork = false,
}) {
  return NodeQualityResult.fromJson({
    'schemaVersion': 1,
    'source': 'selected-proxy',
    'proxyName': name,
    'sampledAt': sampledAt.toUtc().toIso8601String(),
    'network': includeNetwork
        ? {
            'provider': 'cloudflare',
            'status': 'ok',
            'egressIp': '203.0.113.1',
            'colo': 'HKG',
            'country': 'HK',
            'ttfbMs': 50,
          }
        : {'provider': 'cloudflare', 'status': 'not-requested'},
    'quality': {
      'provider': 'ippure',
      'status': status,
      'reason': ?reason,
      if (status == 'ok') 'egressIp': '203.0.113.1',
      if (status == 'ok' && riskScore != null) 'riskScore': riskScore,
    },
  });
}

void main() {
  test('matchesRequest supports purity-only responses', () {
    final now = DateTime.utc(2026, 12, 30, 8, 0, 0);
    final purityOnly = _purityResult(name: 'HK-1', sampledAt: now);
    expect(
      purityOnly.matchesRequest(
        'HK-1',
        includeNetwork: false,
        includeRisk: true,
      ),
      isTrue,
    );
    expect(
      purityOnly.matchesRequest(
        'HK-1',
        includeNetwork: true,
        includeRisk: true,
      ),
      isFalse,
    );
  });

  group('resolveBatchPurityTargets', () {
    final now = DateTime.utc(2026, 12, 30, 8, 0, 0);
    const proxies = [
      Proxy(name: 'DIRECT', type: 'Direct'),
      Proxy(name: 'REJECT', type: 'Reject'),
      Proxy(name: 'Auto Group', type: 'URLTest'),
      Proxy(name: '官网地址: example.com', type: 'Vmess'),
      Proxy(name: 'HK-1', type: 'Vmess'),
      Proxy(name: 'HK-1', type: 'Vmess'),
      Proxy(name: 'JP-1', type: 'Trojan'),
      Proxy(name: 'US-1', type: 'VLESS'),
    ];

    test('filters non-testable entries, deduplicates, and skips fresh scored nodes', () {
      final existing = {
        'HK-1': _purityResult(name: 'HK-1', sampledAt: now, riskScore: 10),
        'JP-1': _purityResult(
          name: 'JP-1',
          sampledAt: now.subtract(const Duration(minutes: 20)),
          riskScore: 22,
        ),
      };
      expect(
        resolveBatchPurityTargets(
          proxies: proxies,
          existingResults: existing,
          now: now,
        ),
        ['JP-1', 'US-1'],
      );
    });

    test('refreshes all testable nodes when all already have fresh scores', () {
      final existing = {
        'HK-1': _purityResult(name: 'HK-1', sampledAt: now, riskScore: 10),
        'JP-1': _purityResult(name: 'JP-1', sampledAt: now, riskScore: 20),
        'US-1': _purityResult(name: 'US-1', sampledAt: now, riskScore: 30),
      };
      expect(
        resolveBatchPurityTargets(
          proxies: proxies,
          existingResults: existing,
          now: now,
        ),
        ['HK-1', 'JP-1', 'US-1'],
      );
    });
  });

  group('runBatchPurityTest', () {
    final now = DateTime.utc(2026, 12, 30, 8, 0, 0);

    test('caps concurrency at 2, retries busy once, and ignores node errors', () async {
      var active = 0;
      var maxActive = 0;
      var busyAttempts = 0;
      final saved = <String>[];
      final progress = <String>[];

      final summary = await runBatchPurityTest(
        targets: const ['A', 'B', 'C', 'D'],
        busyRetryDelay: Duration.zero,
        probe: (name) async {
          active++;
          if (active > maxActive) {
            maxActive = active;
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
          try {
            if (name == 'B') {
              busyAttempts++;
              if (busyAttempts == 1) {
                return _purityResult(
                  name: name,
                  sampledAt: now,
                  status: 'unavailable',
                  reason: 'busy',
                  riskScore: null,
                );
              }
            }
            if (name == 'C') {
              throw StateError('timeout');
            }
            return _purityResult(name: name, sampledAt: now, riskScore: 18);
          } finally {
            active--;
          }
        },
        onResult: (result) => saved.add(result.proxyName),
        onProgress: (completed, total) => progress.add('$completed/$total'),
      );

      expect(maxActive, lessThanOrEqualTo(2));
      expect(busyAttempts, 2);
      expect(saved.toSet(), {'A', 'B', 'D'});
      expect(summary.total, 4);
      expect(summary.completed, 4);
      expect(summary.succeeded, 3);
      expect(summary.cancelled, isFalse);
      expect(progress.last, '4/4');
    });

    test('stops scheduling remaining targets when cancelled', () async {
      var cancelled = false;
      final started = <String>[];
      final gate = Completer<void>();

      final future = runBatchPurityTest(
        targets: const ['A', 'B', 'C', 'D'],
        concurrency: 1,
        isCancelled: () => cancelled,
        probe: (name) async {
          started.add(name);
          await gate.future;
          return _purityResult(name: name, sampledAt: now, riskScore: 12);
        },
        onResult: (_) {},
      );

      await Future<void>.delayed(Duration.zero);
      cancelled = true;
      gate.complete();
      final summary = await future;

      expect(started, ['A']);
      expect(summary.completed, 1);
      expect(summary.succeeded, 1);
      expect(summary.cancelled, isTrue);
    });
  });
}
