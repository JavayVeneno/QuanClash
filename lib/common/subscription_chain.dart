import 'package:quanclash/common/proxy_chain.dart';

/// Auto-discovered native chain embedded in a subscription YAML (e.g., an ISP
/// residential exit group whose members already declare `dialer-proxy` pointing
/// at an entry/relay group). Managed in-place with zero node cloning.
class DiscoveredSubscriptionChain {
  const DiscoveredSubscriptionChain({
    required this.id,
    required this.name,
    required this.entryGroupName,
    required this.exitGroupName,
    required this.entryMemberCount,
    required this.exitMemberCount,
    required this.dialedExitCount,
    required this.exitRequiresDialer,
    required this.dualExitRuleCount,
    this.matchTarget,
  });

  final String id;
  final String name;
  final String entryGroupName;
  final String exitGroupName;
  final int entryMemberCount;
  final int exitMemberCount;
  final int dialedExitCount;
  final bool exitRequiresDialer;
  final int dualExitRuleCount;
  final String? matchTarget;

  bool get hasDualExitSplit => dualExitRuleCount > 0;
}

class SubscriptionTopologyAnalysis {
  const SubscriptionTopologyAnalysis({
    required this.chains,
    required this.entryGroupNames,
    required this.exitGroupNames,
    required this.primaryGroupName,
    required this.ruleCount,
    required this.ruleTargetCounts,
    required this.dualExitRuleCount,
    this.matchTarget,
  });

  final List<DiscoveredSubscriptionChain> chains;
  final Set<String> entryGroupNames;
  final Set<String> exitGroupNames;
  final String? primaryGroupName;
  final int ruleCount;
  final Map<String, int> ruleTargetCounts;
  final int dualExitRuleCount;
  final String? matchTarget;

  bool get isChainedSubscription => chains.isNotEmpty;

  bool get hasDualExitSplit => dualExitRuleCount > 0;

  DiscoveredSubscriptionChain? get primaryChain =>
      chains.isEmpty ? null : chains.first;
}

String? _ruleTarget(String rawRule) {
  final parts = rawRule.split(',').map((e) => e.trim()).toList();
  if (parts.length < 2) {
    return null;
  }
  final action = parts[0].toUpperCase();
  if (action == 'MATCH') {
    return parts[1].isEmpty ? null : parts[1];
  }
  if (parts.length < 3) {
    return null;
  }
  final last = parts.last.toLowerCase();
  if (last == 'no-resolve' || last == 'src') {
    if (parts.length < 4) {
      return null;
    }
    return parts[parts.length - 2];
  }
  return parts.last;
}

/// Statically analyzes [rawConfig] to discover native chained groups
/// (`entry -> exit`) and dual-exit rule splits without cloning any proxy nodes.
SubscriptionTopologyAnalysis analyzeSubscriptionTopology(
  Map<String, dynamic> rawConfig,
) {
  final staticProxies = extractStaticProxies(rawConfig);
  final rawGroups = rawConfig['proxy-groups'];
  final groupsByName = <String, Map<String, dynamic>>{};
  final groupOrder = <String>[];
  if (rawGroups is List) {
    for (final item in rawGroups) {
      if (item is Map && item['name'] is String) {
        final name = (item['name'] as String).trim();
        if (name.isEmpty) {
          continue;
        }
        groupsByName[name] = Map<String, dynamic>.from(item);
        groupOrder.add(name);
      }
    }
  }

  final rawRules = rawConfig['rules'] is List
      ? (rawConfig['rules'] as List).whereType<String>().toList()
      : const <String>[];

  String? matchTarget;
  final ruleTargetCounts = <String, int>{};
  for (final rawRule in rawRules) {
    final trimmed = rawRule.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    final parts = trimmed.split(',').map((e) => e.trim()).toList();
    if (parts.length >= 2 && parts[0].toUpperCase() == 'MATCH') {
      matchTarget = parts[1].isEmpty ? null : parts[1];
    }
    final target = _ruleTarget(trimmed);
    if (target != null && target.isNotEmpty) {
      ruleTargetCounts[target] = (ruleTargetCounts[target] ?? 0) + 1;
    }
  }

  final entryGroupNames = <String>{};
  final exitGroupNames = <String>{};
  final chains = <DiscoveredSubscriptionChain>[];

  for (final groupName in groupOrder) {
    final group = groupsByName[groupName]!;
    final members = group['proxies'] is List
        ? (group['proxies'] as List).whereType<String>().toList()
        : const <String>[];
    if (members.isEmpty) {
      continue;
    }

    final dialerCounts = <String, int>{};
    var concreteMembers = 0;
    var dialedMembers = 0;
    for (final member in members) {
      if (isBuiltinPolicyName(member) || groupsByName.containsKey(member)) {
        continue;
      }
      final node = staticProxies[member];
      if (node == null) {
        continue;
      }
      concreteMembers++;
      final dialer = node['dialer-proxy'];
      if (dialer is String && dialer.trim().isNotEmpty) {
        final target = dialer.trim();
        dialedMembers++;
        dialerCounts[target] = (dialerCounts[target] ?? 0) + 1;
      }
    }

    if (concreteMembers == 0 ||
        dialedMembers == 0 ||
        dialedMembers * 2 < concreteMembers) {
      continue;
    }

    // Dominant dialer-proxy target must be an existing group or proxy.
    final sortedDialers = dialerCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final entryTarget = sortedDialers.first.key;
    if (!groupsByName.containsKey(entryTarget) &&
        !staticProxies.containsKey(entryTarget)) {
      continue;
    }

    final entryMembers = groupsByName[entryTarget]?['proxies'] is List
        ? (groupsByName[entryTarget]!['proxies'] as List)
              .whereType<String>()
              .length
        : 1;

    exitGroupNames.add(groupName);
    if (groupsByName.containsKey(entryTarget)) {
      entryGroupNames.add(entryTarget);
    }

    final splitCount = (matchTarget == groupName && entryTarget != groupName)
        ? (ruleTargetCounts[entryTarget] ?? 0)
        : 0;

    chains.add(
      DiscoveredSubscriptionChain(
        id: 'auto-chain:$entryTarget->$groupName',
        name: '$entryTarget → $groupName',
        entryGroupName: entryTarget,
        exitGroupName: groupName,
        entryMemberCount: entryMembers,
        exitMemberCount: members.length,
        dialedExitCount: dialedMembers,
        exitRequiresDialer: dialedMembers * 2 >= concreteMembers,
        dualExitRuleCount: splitCount,
        matchTarget: matchTarget,
      ),
    );
  }

  // Primary group prefers MATCH target, otherwise first non-entry selector.
  String? primaryGroupName;
  if (matchTarget != null && groupsByName.containsKey(matchTarget)) {
    primaryGroupName = matchTarget;
  } else {
    for (final name in groupOrder) {
      if (name.toUpperCase() == 'GLOBAL' || entryGroupNames.contains(name)) {
        continue;
      }
      final type = (groupsByName[name]?['type'] as String?)?.toLowerCase();
      if (type == 'select') {
        primaryGroupName = name;
        break;
      }
    }
    primaryGroupName ??= groupOrder.isNotEmpty ? groupOrder.first : null;
  }

  var dualExitRuleCount = 0;
  for (final chain in chains) {
    if (chain.dualExitRuleCount > dualExitRuleCount) {
      dualExitRuleCount = chain.dualExitRuleCount;
    }
  }

  return SubscriptionTopologyAnalysis(
    chains: List.unmodifiable(chains),
    entryGroupNames: Set.unmodifiable(entryGroupNames),
    exitGroupNames: Set.unmodifiable(exitGroupNames),
    primaryGroupName: primaryGroupName,
    ruleCount: rawRules.length,
    ruleTargetCounts: Map.unmodifiable(ruleTargetCounts),
    dualExitRuleCount: dualExitRuleCount,
    matchTarget: matchTarget,
  );
}
