import 'dart:convert';

import 'package:quanclash/common/proxy_chain.dart';
import 'package:quanclash/common/subscription_chain.dart';

/// Special id representing "use the subscription's original rules unchanged".
const followSubscriptionRoutingPackId = 'follow-subscription';

enum RoutingPackSource {
  official,
  community,
  autoDiscovered,
  githubUrl,
  custom;

  static RoutingPackSource parse(String? raw) => switch (raw) {
    'official' => RoutingPackSource.official,
    'community' => RoutingPackSource.community,
    'autoDiscovered' || 'auto_discovered' => RoutingPackSource.autoDiscovered,
    'githubUrl' || 'github_url' => RoutingPackSource.githubUrl,
    'custom' => RoutingPackSource.custom,
    _ => RoutingPackSource.custom,
  };

  String get wireValue => switch (this) {
    RoutingPackSource.official => 'official',
    RoutingPackSource.community => 'community',
    RoutingPackSource.autoDiscovered => 'autoDiscovered',
    RoutingPackSource.githubUrl => 'githubUrl',
    RoutingPackSource.custom => 'custom',
  };
}

enum RoutingRole {
  autoCleanExit,
  autoFastEntry,
  autoPrimary,
  direct,
  reject;

  static RoutingRole parse(String? raw) => switch (raw) {
    'autoCleanExit' || 'exit_clean' || '@exit_clean' => RoutingRole.autoCleanExit,
    'autoFastEntry' || 'entry_fast' || '@entry_fast' => RoutingRole.autoFastEntry,
    'autoPrimary' || 'proxy' || '@proxy' => RoutingRole.autoPrimary,
    'direct' || 'DIRECT' || '@direct' => RoutingRole.direct,
    'reject' || 'REJECT' || '@reject' => RoutingRole.reject,
    _ => RoutingRole.autoPrimary,
  };

  String get wireValue => switch (this) {
    RoutingRole.autoCleanExit => 'autoCleanExit',
    RoutingRole.autoFastEntry => 'autoFastEntry',
    RoutingRole.autoPrimary => 'autoPrimary',
    RoutingRole.direct => 'direct',
    RoutingRole.reject => 'reject',
  };
}

class RuleSetSpec {
  const RuleSetSpec({
    required this.name,
    required this.behavior,
    required this.format,
    required this.url,
    this.interval = 86400,
  });

  final String name;
  final String behavior; // 'domain' | 'ipcidr' | 'classical'
  final String format; // 'mrs' | 'yaml' | 'text'
  final String url;
  final int interval;

  factory RuleSetSpec.fromJson(Map<String, dynamic> json) {
    return RuleSetSpec(
      name: (json['name'] as String?) ?? '',
      behavior: (json['behavior'] as String?) ?? 'domain',
      format: (json['format'] as String?) ?? 'yaml',
      url: (json['url'] as String?) ?? '',
      interval: (json['interval'] as num?)?.toInt() ?? 86400,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'behavior': behavior,
    'format': format,
    'url': url,
    'interval': interval,
  };

  String get fileExtension => format == 'mrs' ? 'mrs' : 'yaml';
}

class SmartRouteGroup {
  const SmartRouteGroup({
    required this.id,
    required this.name,
    this.enabled = true,
    this.defaultRole = RoutingRole.autoPrimary,
    this.customTarget,
    this.ruleSets = const [],
    this.inlineRules = const [],
    this.geoFallbackRules = const [],
  });

  final String id;
  final String name;
  final bool enabled;
  final RoutingRole defaultRole;
  final String? customTarget;
  final List<RuleSetSpec> ruleSets;
  final List<String> inlineRules;
  final List<String> geoFallbackRules;

  SmartRouteGroup copyWith({
    String? id,
    String? name,
    bool? enabled,
    RoutingRole? defaultRole,
    String? customTarget,
    bool clearCustomTarget = false,
    List<RuleSetSpec>? ruleSets,
    List<String>? inlineRules,
    List<String>? geoFallbackRules,
  }) {
    return SmartRouteGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      enabled: enabled ?? this.enabled,
      defaultRole: defaultRole ?? this.defaultRole,
      customTarget: clearCustomTarget ? null : (customTarget ?? this.customTarget),
      ruleSets: ruleSets ?? this.ruleSets,
      inlineRules: inlineRules ?? this.inlineRules,
      geoFallbackRules: geoFallbackRules ?? this.geoFallbackRules,
    );
  }

  factory SmartRouteGroup.fromJson(Map<String, dynamic> json) {
    return SmartRouteGroup(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      enabled: json['enabled'] as bool? ?? true,
      defaultRole: RoutingRole.parse(json['defaultRole'] as String?),
      customTarget: json['customTarget'] as String?,
      ruleSets: (json['ruleSets'] as List?)
              ?.whereType<Map>()
              .map((e) => RuleSetSpec.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      inlineRules: (json['inlineRules'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      geoFallbackRules: (json['geoFallbackRules'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'enabled': enabled,
    'defaultRole': defaultRole.wireValue,
    if (customTarget != null && customTarget!.isNotEmpty)
      'customTarget': customTarget,
    'ruleSets': ruleSets.map((e) => e.toJson()).toList(),
    'inlineRules': inlineRules,
    'geoFallbackRules': geoFallbackRules,
  };
}

class RoutingPack {
  const RoutingPack({
    required this.id,
    required this.name,
    this.description = '',
    required this.source,
    this.tier = 'custom',
    this.repo,
    this.stars,
    this.upstreamUrl,
    this.parentPackId,
    this.sourceProfileId,
    this.bypassLocalLoopback = true,
    this.fallbackRole = RoutingRole.autoCleanExit,
    this.groups = const [],
    this.rawRules = const [],
    this.hasDualExitWarning = false,
    this.dualExitCount = 0,
  });

  final String id;
  final String name;
  final String description;
  final RoutingPackSource source;
  final String tier; // 'official' | 'default' | 'runner_up' | 'auto' | 'custom'
  final String? repo;
  final String? stars;
  final String? upstreamUrl;
  final String? parentPackId;
  final int? sourceProfileId;
  final bool bypassLocalLoopback;
  final RoutingRole fallbackRole;
  final List<SmartRouteGroup> groups;
  final List<String> rawRules;
  final bool hasDualExitWarning;
  final int dualExitCount;

  bool get isEditable =>
      source == RoutingPackSource.custom ||
      source == RoutingPackSource.githubUrl;

  RoutingPack copyWith({
    String? id,
    String? name,
    String? description,
    RoutingPackSource? source,
    String? tier,
    String? repo,
    String? stars,
    String? upstreamUrl,
    String? parentPackId,
    int? sourceProfileId,
    bool? bypassLocalLoopback,
    RoutingRole? fallbackRole,
    List<SmartRouteGroup>? groups,
    List<String>? rawRules,
    bool? hasDualExitWarning,
    int? dualExitCount,
  }) {
    return RoutingPack(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      source: source ?? this.source,
      tier: tier ?? this.tier,
      repo: repo ?? this.repo,
      stars: stars ?? this.stars,
      upstreamUrl: upstreamUrl ?? this.upstreamUrl,
      parentPackId: parentPackId ?? this.parentPackId,
      sourceProfileId: sourceProfileId ?? this.sourceProfileId,
      bypassLocalLoopback: bypassLocalLoopback ?? this.bypassLocalLoopback,
      fallbackRole: fallbackRole ?? this.fallbackRole,
      groups: groups ?? this.groups,
      rawRules: rawRules ?? this.rawRules,
      hasDualExitWarning: hasDualExitWarning ?? this.hasDualExitWarning,
      dualExitCount: dualExitCount ?? this.dualExitCount,
    );
  }

  factory RoutingPack.fromJson(Map<String, dynamic> json) {
    return RoutingPack(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      source: RoutingPackSource.parse(json['source'] as String?),
      tier: (json['tier'] as String?) ?? 'custom',
      repo: json['repo'] as String?,
      stars: json['stars'] as String?,
      upstreamUrl: json['upstreamUrl'] as String?,
      parentPackId: json['parentPackId'] as String?,
      sourceProfileId: (json['sourceProfileId'] as num?)?.toInt(),
      bypassLocalLoopback: json['bypassLocalLoopback'] as bool? ?? true,
      fallbackRole: RoutingRole.parse(json['fallbackRole'] as String?),
      groups: (json['groups'] as List?)
              ?.whereType<Map>()
              .map(
                (e) => SmartRouteGroup.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList() ??
          const [],
      rawRules: (json['rawRules'] as List?)?.whereType<String>().toList() ??
          const [],
      hasDualExitWarning: json['hasDualExitWarning'] as bool? ?? false,
      dualExitCount: (json['dualExitCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'source': source.wireValue,
    'tier': tier,
    if (repo != null) 'repo': repo,
    if (stars != null) 'stars': stars,
    if (upstreamUrl != null) 'upstreamUrl': upstreamUrl,
    if (parentPackId != null) 'parentPackId': parentPackId,
    if (sourceProfileId != null) 'sourceProfileId': sourceProfileId,
    'bypassLocalLoopback': bypassLocalLoopback,
    'fallbackRole': fallbackRole.wireValue,
    'groups': groups.map((e) => e.toJson()).toList(),
    if (rawRules.isNotEmpty) 'rawRules': rawRules,
    if (hasDualExitWarning) 'hasDualExitWarning': hasDualExitWarning,
    if (dualExitCount > 0) 'dualExitCount': dualExitCount,
  };
}

class RoutingManifest {
  const RoutingManifest({
    required this.schemaVersion,
    required this.updatedAt,
    required this.manifestUrls,
    required this.officialPacks,
    required this.communityPacks,
  });

  final int schemaVersion;
  final String updatedAt;
  final List<String> manifestUrls;
  final List<RoutingPack> officialPacks;
  final List<RoutingPack> communityPacks;

  List<RoutingPack> get allCatalogPacks => [
    ...officialPacks,
    ...communityPacks,
  ];
}

class SmartRoutingState {
  const SmartRoutingState({
    this.activePackId = followSubscriptionRoutingPackId,
    this.officialPacks = const [],
    this.communityPacks = const [],
    this.customPacks = const [],
    this.autoDiscoveredPacks = const [],
    this.manifestUrls = const [],
    this.lastSyncedAt,
    this.syncing = false,
    this.lastError,
  });

  final String activePackId;
  final List<RoutingPack> officialPacks;
  final List<RoutingPack> communityPacks;
  final List<RoutingPack> customPacks;
  final List<RoutingPack> autoDiscoveredPacks;
  final List<String> manifestUrls;
  final DateTime? lastSyncedAt;
  final bool syncing;
  final String? lastError;

  List<RoutingPack> get allPacks => [
    ...officialPacks,
    ...communityPacks,
    ...customPacks,
    ...autoDiscoveredPacks,
  ];

  RoutingPack? findPack(String id) {
    if (id == followSubscriptionRoutingPackId) {
      return null;
    }
    for (final pack in allPacks) {
      if (pack.id == id) {
        return pack;
      }
    }
    return null;
  }

  RoutingPack? get activePack => findPack(activePackId);

  SmartRoutingState copyWith({
    String? activePackId,
    List<RoutingPack>? officialPacks,
    List<RoutingPack>? communityPacks,
    List<RoutingPack>? customPacks,
    List<RoutingPack>? autoDiscoveredPacks,
    List<String>? manifestUrls,
    DateTime? lastSyncedAt,
    bool? syncing,
    String? lastError,
    bool clearError = false,
  }) {
    return SmartRoutingState(
      activePackId: activePackId ?? this.activePackId,
      officialPacks: officialPacks ?? this.officialPacks,
      communityPacks: communityPacks ?? this.communityPacks,
      customPacks: customPacks ?? this.customPacks,
      autoDiscoveredPacks: autoDiscoveredPacks ?? this.autoDiscoveredPacks,
      manifestUrls: manifestUrls ?? this.manifestUrls,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      syncing: syncing ?? this.syncing,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  factory SmartRoutingState.fromPersistedJson(Map<String, dynamic> json) {
    return SmartRoutingState(
      activePackId: (json['activePackId'] as String?) ??
          followSubscriptionRoutingPackId,
      customPacks: (json['customPacks'] as List?)
              ?.whereType<Map>()
              .map((e) => RoutingPack.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      lastSyncedAt: (json['lastSyncedAt'] as String?) != null
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toPersistedJson() => {
    'activePackId': activePackId,
    'customPacks': customPacks.map((e) => e.toJson()).toList(),
    if (lastSyncedAt != null) 'lastSyncedAt': lastSyncedAt!.toUtc().toIso8601String(),
  };
}

RoutingManifest parseRoutingManifestJson(String rawJson) {
  final map = jsonDecode(rawJson) as Map<String, dynamic>;
  return RoutingManifest(
    schemaVersion: (map['schemaVersion'] as num?)?.toInt() ?? 1,
    updatedAt: (map['updatedAt'] as String?) ?? '',
    manifestUrls: (map['manifestUrls'] as List?)
            ?.whereType<String>()
            .toList() ??
        const [],
    officialPacks: (map['officialPacks'] as List?)
            ?.whereType<Map>()
            .map((e) => RoutingPack.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
    communityPacks: (map['communityPacks'] as List?)
            ?.whereType<Map>()
            .map((e) => RoutingPack.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
  );
}

/// Discovers native rules inside a subscription profile (Magpie-style auto-discovery).
RoutingPack? discoverSubscriptionRoutingPack({
  required int profileId,
  required String profileLabel,
  required Map<String, dynamic> rawConfig,
}) {
  final rawRules = rawConfig['rules'] is List
      ? (rawConfig['rules'] as List).whereType<String>().toList()
      : const <String>[];
  if (rawRules.isEmpty) {
    return null;
  }
  final topology = analyzeSubscriptionTopology(rawConfig);
  final summaryParts = <String>[
    'auto/sub-$profileId',
    '${rawRules.length} 条规则',
    if (topology.isChainedSubscription) '链式拓扑（${topology.chains.first.name}）',
    if (topology.hasDualExitSplit)
      '⚠️ ${topology.dualExitRuleCount} 条规则绕过落地走前置',
  ];
  return RoutingPack(
    id: 'auto-sub-$profileId',
    name: profileLabel.trim().isEmpty ? '订阅 #$profileId' : profileLabel.trim(),
    description: summaryParts.join(' · '),
    source: RoutingPackSource.autoDiscovered,
    tier: 'auto',
    sourceProfileId: profileId,
    bypassLocalLoopback: true,
    fallbackRole: RoutingRole.autoCleanExit,
    rawRules: rawRules,
    hasDualExitWarning: topology.hasDualExitSplit,
    dualExitCount: topology.dualExitRuleCount,
  );
}

/// Forks any catalog or auto-discovered pack into an editable local custom pack.
RoutingPack forkRoutingPack(
  RoutingPack source, {
  required String newId,
  String? customName,
}) {
  return source.copyWith(
    id: newId,
    name: customName ?? '${source.name}（副本）',
    source: RoutingPackSource.custom,
    tier: 'custom',
    parentPackId: source.id,
    stars: null,
  );
}

/// Parses raw YAML/text rules from a GitHub URL into a custom `RoutingPack`.
List<String> extractRulesFromText(String rawText) {
  final lines = rawText.replaceAll('\r\n', '\n').split('\n');
  final rules = <String>[];
  var inRulesSection = false;
  var sawYamlRulesKey = false;
  for (final rawLine in lines) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }
    if (trimmed == 'rules:' || trimmed == 'payload:') {
      inRulesSection = true;
      sawYamlRulesKey = true;
      continue;
    }
    if (sawYamlRulesKey &&
        !rawLine.startsWith(' ') &&
        !rawLine.startsWith('\t') &&
        !trimmed.startsWith('-') &&
        trimmed.endsWith(':')) {
      inRulesSection = false;
      continue;
    }
    if (sawYamlRulesKey && !inRulesSection) {
      continue;
    }
    var item = trimmed;
    if (item.startsWith('- ')) {
      item = item.substring(2).trim();
    }
    if ((item.startsWith("'") && item.endsWith("'")) ||
        (item.startsWith('"') && item.endsWith('"'))) {
      item = item.substring(1, item.length - 1).trim();
    }
    if (item.contains(',')) {
      rules.add(item);
    }
  }
  return rules;
}

RoutingPack createGitHubRoutingPack({
  required String id,
  required String name,
  required String url,
  String? rawContent,
}) {
  final parsedRules = rawContent != null ? extractRulesFromText(rawContent) : const <String>[];
  return RoutingPack(
    id: id,
    name: name.trim().isEmpty ? 'GitHub 规则订阅' : name.trim(),
    description: '外部规则订阅 · ${parsedRules.isEmpty ? "待同步或自动 Geo 兜底" : "${parsedRules.length} 条规则"}',
    source: RoutingPackSource.githubUrl,
    tier: 'custom',
    upstreamUrl: url.trim(),
    bypassLocalLoopback: true,
    fallbackRole: RoutingRole.autoCleanExit,
    rawRules: parsedRules,
  );
}

const List<String> localLoopbackBypassRules = [
  'IP-CIDR,127.0.0.0/8,DIRECT,no-resolve',
  'IP-CIDR6,::1/128,DIRECT,no-resolve',
  'DOMAIN,localhost,DIRECT',
];

String _resolveRoleTarget({
  required RoutingRole role,
  required SubscriptionTopologyAnalysis topology,
  String? preferredExit,
  String? preferredEntry,
  String? preferredPrimary,
}) {
  final cleanExit = preferredExit ??
      topology.primaryChain?.exitGroupName ??
      topology.primaryGroupName ??
      'DIRECT';
  final fastEntry = preferredEntry ??
      topology.primaryChain?.entryGroupName ??
      topology.primaryGroupName ??
      cleanExit;
  final primary = preferredPrimary ?? topology.primaryGroupName ?? cleanExit;
  return switch (role) {
    RoutingRole.autoCleanExit => cleanExit,
    RoutingRole.autoFastEntry => fastEntry,
    RoutingRole.autoPrimary => primary,
    RoutingRole.direct => 'DIRECT',
    RoutingRole.reject => 'REJECT',
  };
}

String _resolveRuleLine(
  String rawRule, {
  required String defaultTarget,
  required SubscriptionTopologyAnalysis topology,
}) {
  var line = rawRule.trim();
  if (line.isEmpty) {
    return '';
  }
  line = line
      .replaceAll('@exit_clean', _resolveRoleTarget(role: RoutingRole.autoCleanExit, topology: topology))
      .replaceAll('@entry_fast', _resolveRoleTarget(role: RoutingRole.autoFastEntry, topology: topology))
      .replaceAll('@proxy', _resolveRoleTarget(role: RoutingRole.autoPrimary, topology: topology))
      .replaceAll('@direct', 'DIRECT')
      .replaceAll('@reject', 'REJECT');

  final parts = line.split(',').map((e) => e.trim()).toList();
  if (parts.length == 2) {
    if (parts[0].toUpperCase() == 'MATCH') {
      return line;
    }
    return '${parts[0]},${parts[1]},$defaultTarget';
  }
  if (parts.length == 3 &&
      (parts[2].toLowerCase() == 'no-resolve' || parts[2].toLowerCase() == 'src')) {
    return '${parts[0]},${parts[1]},$defaultTarget,${parts[2]}';
  }
  return line;
}

class SmartRoutingApplyResult {
  const SmartRoutingApplyResult({
    required this.config,
    required this.appliedPackId,
    required this.resolvedTargetsByGroup,
    required this.usedRemoteRuleSets,
    required this.usedOfflineGeoFallback,
    required this.warnings,
  });

  final Map<String, dynamic> config;
  final String appliedPackId;
  final Map<String, String> resolvedTargetsByGroup;
  final int usedRemoteRuleSets;
  final int usedOfflineGeoFallback;
  final List<String> warnings;
}

/// Applies [pack] onto a deep copy of [rawConfig], resolving abstract roles
/// (`autoCleanExit`, `autoFastEntry`, `autoPrimary`, `direct`, `reject`) against
/// the active subscription's topology. Safe for both Mihomo and Seraph.
SmartRoutingApplyResult applySmartRouting(
  Map<String, dynamic> rawConfig,
  RoutingPack? pack, {
  Map<String, String> cachedRuleSetPaths = const {},
}) {
  if (pack == null || pack.id == followSubscriptionRoutingPackId) {
    return SmartRoutingApplyResult(
      config: rawConfig,
      appliedPackId: followSubscriptionRoutingPackId,
      resolvedTargetsByGroup: const {},
      usedRemoteRuleSets: 0,
      usedOfflineGeoFallback: 0,
      warnings: const [],
    );
  }

  final config = jsonDecode(jsonEncode(rawConfig)) as Map<String, dynamic>;
  final topology = analyzeSubscriptionTopology(config);
  final fallbackTarget = _resolveRoleTarget(
    role: pack.fallbackRole,
    topology: topology,
  );

  // Raw-rules packs (auto-discovered subscription rules, raw GitHub YAML, or forked raw rules).
  if (pack.groups.isEmpty && pack.rawRules.isNotEmpty) {
    final existingNames = extractExistingProxyAndGroupNames(config);
    final rules = <String>[
      if (pack.bypassLocalLoopback) ...localLoopbackBypassRules,
    ];
    final warnings = <String>[];
    var hasMatch = false;
    for (final raw in pack.rawRules) {
      final resolved = _resolveRuleLine(
        raw,
        defaultTarget: fallbackTarget,
        topology: topology,
      );
      if (resolved.isEmpty) {
        continue;
      }
      final parts = resolved.split(',').map((e) => e.trim()).toList();
      if (parts.length >= 2 && parts[0].toUpperCase() == 'MATCH') {
        hasMatch = true;
        final target = parts[1];
        if (!isBuiltinPolicyName(target) && !existingNames.contains(target)) {
          rules.add('MATCH,$fallbackTarget');
          warnings.add('remapped-missing-match:$target->$fallbackTarget');
        } else {
          rules.add(resolved);
        }
        continue;
      }
      final isOpt = parts.length >= 4 &&
          (parts.last.toLowerCase() == 'no-resolve' ||
              parts.last.toLowerCase() == 'src');
      final targetIdx = isOpt ? parts.length - 2 : parts.length - 1;
      if (targetIdx >= 2) {
        final target = parts[targetIdx];
        if (!isBuiltinPolicyName(target) && !existingNames.contains(target)) {
          parts[targetIdx] = fallbackTarget;
          rules.add(parts.join(','));
          continue;
        }
      }
      rules.add(resolved);
    }
    if (!hasMatch) {
      rules.add('MATCH,$fallbackTarget');
    }
    config['rules'] = rules;
    return SmartRoutingApplyResult(
      config: config,
      appliedPackId: pack.id,
      resolvedTargetsByGroup: const {},
      usedRemoteRuleSets: 0,
      usedOfflineGeoFallback: 0,
      warnings: warnings,
    );
  }

  // Group-based smart routing packs (official built-in, community catalog, or forked visual packs).
  final groupsList = config['proxy-groups'] is List
      ? List<dynamic>.from(config['proxy-groups'] as List)
      : <dynamic>[];
  final existingGroupNames = groupsList
      .whereType<Map>()
      .map((g) => g['name'])
      .whereType<String>()
      .toSet();
  final ruleProviders = config['rule-providers'] is Map
      ? Map<String, dynamic>.from(config['rule-providers'] as Map)
      : <String, dynamic>{};

  final candidateTargets = <String>[
    if (topology.primaryChain != null) ...[
      topology.primaryChain!.exitGroupName,
      topology.primaryChain!.entryGroupName,
    ],
    if (topology.primaryGroupName != null) topology.primaryGroupName!,
    for (final name in existingGroupNames)
      if (name.toUpperCase() != 'GLOBAL') name,
  ];
  final dedupTargets = candidateTargets.toSet().toList();

  final rules = <String>[
    if (pack.bypassLocalLoopback) ...localLoopbackBypassRules,
  ];
  final resolvedTargets = <String, String>{};
  var usedRemoteRuleSets = 0;
  var usedOfflineGeoFallback = 0;

  for (final group in pack.groups) {
    if (!group.enabled) {
      continue;
    }
    final defaultTarget = (group.customTarget != null &&
            group.customTarget!.trim().isNotEmpty)
        ? group.customTarget!.trim()
        : _resolveRoleTarget(role: group.defaultRole, topology: topology);

    final String ruleTarget;
    if (group.defaultRole == RoutingRole.direct &&
        (group.customTarget == null || group.customTarget!.trim().isEmpty)) {
      ruleTarget = 'DIRECT';
    } else if (group.defaultRole == RoutingRole.reject &&
        (group.customTarget == null || group.customTarget!.trim().isEmpty)) {
      ruleTarget = 'REJECT';
    } else {
      final groupName = group.name.trim();
      final members = <String>[
        defaultTarget,
        for (final t in dedupTargets)
          if (t != defaultTarget && t != groupName) t,
        if (defaultTarget != 'DIRECT') 'DIRECT',
        if (defaultTarget != 'REJECT') 'REJECT',
      ];
      if (!existingGroupNames.contains(groupName)) {
        groupsList.add(<String, dynamic>{
          'name': groupName,
          'type': 'select',
          'proxies': members,
        });
        existingGroupNames.add(groupName);
      }
      ruleTarget = groupName;
    }
    resolvedTargets[group.id] = defaultTarget;

    // Hybrid rule compilation: prefer cached local RULE-SETs; fall back instantly to bundled Geo.
    final allCached = group.ruleSets.isNotEmpty &&
        group.ruleSets.every((rs) => cachedRuleSetPaths.containsKey(rs.name));
    if (allCached) {
      for (final rs in group.ruleSets) {
        final localPath = cachedRuleSetPaths[rs.name]!;
        ruleProviders[rs.name] = <String, dynamic>{
          'type': 'http',
          'behavior': rs.behavior,
          'format': rs.format,
          'url': rs.url,
          'path': localPath,
          'interval': rs.interval,
        };
        final suffix = rs.behavior == 'ipcidr' ? ',no-resolve' : '';
        rules.add('RULE-SET,${rs.name},$ruleTarget$suffix');
        usedRemoteRuleSets++;
      }
    } else {
      for (final geo in group.geoFallbackRules) {
        rules.add(
          _resolveRuleLine(geo, defaultTarget: ruleTarget, topology: topology),
        );
        usedOfflineGeoFallback++;
      }
    }

    for (final inline in group.inlineRules) {
      final resolved = _resolveRuleLine(
        inline,
        defaultTarget: ruleTarget,
        topology: topology,
      );
      if (resolved.isNotEmpty) {
        rules.add(resolved);
      }
    }
  }

  // Also preserve any pack-level extra raw rules right before MATCH.
  for (final raw in pack.rawRules) {
    final resolved = _resolveRuleLine(
      raw,
      defaultTarget: fallbackTarget,
      topology: topology,
    );
    if (resolved.isNotEmpty && !resolved.toUpperCase().startsWith('MATCH,')) {
      rules.add(resolved);
    }
  }

  rules.add('MATCH,$fallbackTarget');
  config['proxy-groups'] = groupsList;
  config['rules'] = rules;
  if (ruleProviders.isNotEmpty) {
    config['rule-providers'] = ruleProviders;
  }

  return SmartRoutingApplyResult(
    config: config,
    appliedPackId: pack.id,
    resolvedTargetsByGroup: resolvedTargets,
    usedRemoteRuleSets: usedRemoteRuleSets,
    usedOfflineGeoFallback: usedOfflineGeoFallback,
    warnings: const [],
  );
}
