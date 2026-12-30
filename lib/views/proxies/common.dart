import 'dart:math' as math;

import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'grouping.dart';

double get listHeaderHeight {
  final measure = globalState.measure;
  return 20 + measure.titleMediumHeight + 4 + measure.bodyMediumHeight + 2;
}

double getItemHeight(ProxyCardType proxyCardType) {
  final measure = globalState.measure;
  final baseHeight =
      16 + measure.bodyMediumHeight * 2 + measure.bodySmallHeight + 8 + 4;
  return switch (proxyCardType) {
    ProxyCardType.expand => baseHeight + measure.labelSmallHeight + 6,
    ProxyCardType.shrink => baseHeight,
    ProxyCardType.min => baseHeight - measure.bodyMediumHeight,
  };
}

List<Group> getCurrentGroups() {
  return globalState.container.read(currentGroupsStateProvider).value;
}

List<Group> getGroups() {
  return globalState.container.read(groupsProvider);
}

String? getCurrentGroupName() {
  return globalState.container.read(
    currentProfileProvider.select((state) => state?.currentGroupName),
  );
}

void updateCurrentGroupName(String groupName) {
  globalState.container
      .read(proxiesActionProvider.notifier)
      .updateCurrentGroupName(groupName);
}

void updateCurrentUnfoldSet(Set<String> value) {
  globalState.container
      .read(proxiesActionProvider.notifier)
      .updateCurrentUnfoldSet(value);
}

Future<void> proxyDelayTest(Proxy proxy, [String? testUrl]) async {
  final ref = globalState.container;
  final groups = getGroups();
  final selectedMap = ref.read(
    currentProfileProvider.select((state) => state?.selectedMap ?? {}),
  );
  final state = computeRealSelectedProxyState(
    proxy.name,
    groups: groups,
    selectedMap: selectedMap,
  );
  final currentTestUrl = state.testUrl.takeFirstValid([
    ref.read(realTestUrlProvider(testUrl)),
  ]);
  if (state.proxyName.isEmpty) {
    return;
  }
  ref
      .read(proxiesActionProvider.notifier)
      .setDelay(Delay(url: currentTestUrl, name: state.proxyName, value: 0));
  ref
      .read(proxiesActionProvider.notifier)
      .setDelay(await coreController.getDelay(currentTestUrl, state.proxyName));
}

Future<void> delayTest(List<Proxy> proxies, [String? testUrl]) async {
  final delayProxies = proxies.map<Future>((proxy) async {
    await proxyDelayTest(proxy, testUrl);
  }).toList();

  final batchesDelayProxies = delayProxies.batch(100);
  for (final batchDelayProxies in batchesDelayProxies) {
    await Future.wait(batchDelayProxies);
  }
  globalState.container.read(sortNumProvider.notifier).add();
}

double getScrollToSelectedOffset({
  required String groupName,
  required List<Proxy> proxies,
}) {
  final ref = globalState.container;
  final columns = ref.read(proxiesColumnsProvider);
  final proxyCardType = ref.read(
    proxiesStyleSettingProvider.select((state) => state.cardType),
  );
  final selectedProxyName = ref.read(selectedProxyNameProvider(groupName));
  final findSelectedIndex = proxies.indexWhere(
    (proxy) => proxy.name == selectedProxyName,
  );
  final selectedIndex = findSelectedIndex != -1 ? findSelectedIndex : 0;
  final rows = (selectedIndex / columns).floor();
  return rows * getItemHeight(proxyCardType) + (rows - 1) * 8;
}

class BatchPuritySummary {
  const BatchPuritySummary({
    required this.total,
    required this.completed,
    required this.succeeded,
    required this.cancelled,
  });

  final int total;
  final int completed;
  final int succeeded;
  final bool cancelled;
}

/// Resolves testable concrete nodes for a batch purity scan.
///
/// Skips policy groups, built-in policies (`DIRECT`, `REJECT`, etc.), and
/// provider announcement rows, deduplicates by name, and probes only
/// untested/stale nodes when any exist (otherwise refreshes all nodes).
List<String> resolveBatchPurityTargets({
  required List<Proxy> proxies,
  Map<String, NodeQualityResult> existingResults = const {},
  DateTime? now,
}) {
  final current = (now ?? DateTime.now()).toUtc();
  final seen = <String>{};
  final candidates = <String>[];
  for (final proxy in proxies) {
    final name = proxy.name;
    if (name.isEmpty ||
        !seen.add(name) ||
        GroupTypeExtension.valueList.contains(proxy.type) ||
        isReservedProxyName(name) ||
        isProviderInfoProxyName(name)) {
      continue;
    }
    candidates.add(name);
  }
  final pending = candidates.where((name) {
    final result = existingResults[name];
    return result == null ||
        result.quality.riskScore == null ||
        !isNodeQualityFresh(result, now: current);
  }).toList();
  return pending.isNotEmpty ? pending : candidates;
}

/// Runs purity probes across [targets] with bounded concurrency matching the
/// Go core's slot limit (`nodeQualitySlots = 2`).
Future<BatchPuritySummary> runBatchPurityTest({
  required List<String> targets,
  required Future<NodeQualityResult> Function(String proxyName) probe,
  required void Function(NodeQualityResult result) onResult,
  void Function(int completed, int total)? onProgress,
  bool Function()? isCancelled,
  int concurrency = 2,
  Duration busyRetryDelay = const Duration(milliseconds: 600),
}) async {
  if (targets.isEmpty) {
    return const BatchPuritySummary(
      total: 0,
      completed: 0,
      succeeded: 0,
      cancelled: false,
    );
  }
  var nextIndex = 0;
  var completed = 0;
  var succeeded = 0;
  final workerCount = math.min(math.max(1, concurrency), targets.length);

  Future<void> worker() async {
    while (true) {
      if (isCancelled?.call() ?? false) {
        return;
      }
      if (nextIndex >= targets.length) {
        return;
      }
      final target = targets[nextIndex++];
      try {
        var result = await probe(target);
        if (result.quality.reason == 'busy' &&
            !(isCancelled?.call() ?? false)) {
          await Future<void>.delayed(busyRetryDelay);
          if (!(isCancelled?.call() ?? false)) {
            result = await probe(target);
          }
        }
        if (result.quality.status == NodeQualityStatus.ok &&
            result.quality.riskScore != null) {
          succeeded++;
          onResult(result);
        }
      } catch (_) {
        // Ignore single-node failures so one dead node cannot abort the batch.
      } finally {
        completed++;
        onProgress?.call(completed, targets.length);
      }
    }
  }

  await Future.wait([
    for (var i = 0; i < workerCount; i++) worker(),
  ]);
  return BatchPuritySummary(
    total: targets.length,
    completed: completed,
    succeeded: succeeded,
    cancelled: isCancelled?.call() ?? false,
  );
}
