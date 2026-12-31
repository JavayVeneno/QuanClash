import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';

List<Group> computeSort({
  required List<Group> groups,
  required ProxiesSortType sortType,
  required DelayMap delayMap,
  required Map<String, String> selectedMap,
  required String defaultTestUrl,
  bool sortAscending = true,
  Map<String, int> riskScoreMap = const {},
}) {
  List<Proxy> sortOfDelay({
    required List<Group> groups,
    required List<Proxy> proxies,
    required DelayMap delayMap,
    required Map<String, String> selectedMap,
    required String testUrl,
    required bool ascending,
  }) {
    return List.of(proxies)..sort((a, b) {
      final aDelayState = computeProxyDelayState(
        proxyName: a.name,
        testUrl: testUrl,
        groups: groups,
        selectedMap: selectedMap,
        delayMap: delayMap,
      );
      final bDelayState = computeProxyDelayState(
        proxyName: b.name,
        testUrl: testUrl,
        groups: groups,
        selectedMap: selectedMap,
        delayMap: delayMap,
      );
      if (aDelayState.priority != bDelayState.priority) {
        return aDelayState.priority.compareTo(bDelayState.priority);
      }
      if (aDelayState.priority == 0 && aDelayState.delay != bDelayState.delay) {
        final cmp = aDelayState.delay.compareTo(bDelayState.delay);
        return ascending ? cmp : -cmp;
      }
      if (aDelayState.group && !bDelayState.group) return -1;
      if (!aDelayState.group && bDelayState.group) return 1;
      return 0;
    });
  }

  List<Proxy> sortOfName(List<Proxy> proxies, {required bool ascending}) {
    return List.of(proxies)..sort((a, b) {
      final cmp = a.name.compareTo(b.name);
      return ascending ? cmp : -cmp;
    });
  }

  int? resolveRiskScore(Proxy proxy) {
    final direct = riskScoreMap[proxy.name];
    if (direct != null) {
      return direct;
    }
    final realName = computeRealSelectedProxyState(
      proxy.name,
      groups: groups,
      selectedMap: selectedMap,
    ).proxyName;
    return riskScoreMap[realName];
  }

  List<Proxy> sortOfPurity(List<Proxy> proxies, {required bool ascending}) {
    final indexMap = <String, int>{
      for (var i = 0; i < proxies.length; i++) proxies[i].name: i,
    };
    return List.of(proxies)..sort((a, b) {
      final aScore = resolveRiskScore(a);
      final bScore = resolveRiskScore(b);
      if (aScore != null && bScore == null) return -1;
      if (aScore == null && bScore != null) return 1;
      if (aScore != null && bScore != null && aScore != bScore) {
        final cmp = aScore.compareTo(bScore);
        return ascending ? cmp : -cmp;
      }
      return (indexMap[a.name] ?? 0).compareTo(indexMap[b.name] ?? 0);
    });
  }

  return groups.map((group) {
    final proxies = group.all;
    final newProxies = switch (sortType) {
      ProxiesSortType.none => proxies,
      ProxiesSortType.delay => sortOfDelay(
        groups: groups,
        proxies: proxies,
        delayMap: delayMap,
        selectedMap: selectedMap,
        testUrl: group.testUrl.takeFirstValid([defaultTestUrl]),
        ascending: sortAscending,
      ),
      ProxiesSortType.name => sortOfName(proxies, ascending: sortAscending),
      ProxiesSortType.purity => sortOfPurity(proxies, ascending: sortAscending),
    };
    return group.copyWith(all: newProxies);
  }).toList();
}

SelectedProxyState getRealSelectedProxyState(
  SelectedProxyState state, {
  required List<Group> groups,
  required Map<String, String> selectedMap,
}) {
  if (state.proxyName.isEmpty) return state;
  final index = groups.indexWhere((element) => element.name == state.proxyName);
  final newState = state.copyWith(group: true);
  if (index == -1) return newState;
  final group = groups[index];
  final currentSelectedName = group.getCurrentSelectedName(
    selectedMap[newState.proxyName] ?? '',
  );
  if (currentSelectedName.isEmpty) {
    return newState;
  }
  return getRealSelectedProxyState(
    newState.copyWith(proxyName: currentSelectedName, testUrl: group.testUrl),
    groups: groups,
    selectedMap: selectedMap,
  );
}

SelectedProxyState computeRealSelectedProxyState(
  String proxyName, {
  required List<Group> groups,
  required Map<String, String> selectedMap,
}) {
  return getRealSelectedProxyState(
    SelectedProxyState(proxyName: proxyName),
    groups: groups,
    selectedMap: selectedMap,
  );
}

/// Pseudo-proxy names that never identify a dialing node.
const reservedProxyNames = {
  'DIRECT',
  'REJECT',
  'REJECT-DROP',
  'PASS',
  'COMPATIBLE',
  'RULES',
  'GLOBAL',
};

bool isReservedProxyName(String name) =>
    reservedProxyNames.contains(name.toUpperCase());

/// Pick the group whose selection best represents the node traffic uses.
///
/// mihomo always exposes a `GLOBAL` selector whose default selection is
/// `DIRECT`. Taking the first selector group therefore pinned the tray panel
/// and the risk-index probe to DIRECT even when rule mode was routing through
/// a real node. Prefer the group the user last opened, then any group whose
/// selection resolves to a real proxy.
Group? computeCurrentGroup(
  List<Group> groups, {
  String? preferredName,
  Map<String, String> selectedMap = const {},
  Mode? mode,
}) {
  Group? withSelection(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    final group = groups.getGroup(name);
    if (group == null || (group.now?.isEmpty ?? true)) {
      return null;
    }
    return group;
  }

  if (mode == Mode.global) {
    final globalGroup = withSelection(GroupName.GLOBAL.name);
    if (globalGroup != null) {
      return globalGroup;
    }
  }

  bool usable(Group group) {
    final now = group.now;
    if (now == null || now.isEmpty || group.name.toUpperCase() == 'GLOBAL') {
      return false;
    }
    final state = computeRealSelectedProxyState(
      now,
      groups: groups,
      selectedMap: selectedMap,
    );
    return !isReservedProxyName(state.proxyName);
  }

  final preferred = withSelection(preferredName);
  if (preferred != null && usable(preferred)) {
    return preferred;
  }
  for (final group in groups) {
    if (group.type == GroupType.Selector && usable(group)) {
      return group;
    }
  }
  for (final group in groups) {
    if (usable(group)) {
      return group;
    }
  }
  // Nothing resolves to a real node (direct-only profile): keep the explicit
  // selection so the UI can still show what is active.
  return preferred ?? (groups.isEmpty ? null : withSelection(groups.first.name));
}

DelayState computeProxyDelayState({
  required String proxyName,
  required String testUrl,
  required List<Group> groups,
  required Map<String, String> selectedMap,
  required DelayMap delayMap,
}) {
  final state = computeRealSelectedProxyState(
    proxyName,
    groups: groups,
    selectedMap: selectedMap,
  );
  final currentDelayMap =
      delayMap[state.testUrl.takeFirstValid([testUrl])] ?? {};
  final delay = currentDelayMap[state.proxyName];
  return DelayState(delay: delay ?? 0, group: state.group);
}
