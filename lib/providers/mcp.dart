import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:quanclash/common/common.dart';
import 'package:quanclash/common/smart_routing.dart';
import 'package:quanclash/common/subscription_chain.dart';
import 'package:quanclash/core/controller.dart';
import 'package:quanclash/core/mcp_server.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/providers/smart_routing.dart';

class McpRuntimeState {
  const McpRuntimeState({
    required this.config,
    this.running = false,
    this.boundPort = 0,
    this.lastError,
    this.auditLog = const [],
  });

  final McpConfig config;
  final bool running;
  final int boundPort;
  final String? lastError;
  final List<McpAuditEntry> auditLog;

  McpRuntimeState copyWith({
    McpConfig? config,
    bool? running,
    int? boundPort,
    String? lastError,
    bool clearError = false,
    List<McpAuditEntry>? auditLog,
  }) {
    return McpRuntimeState(
      config: config ?? this.config,
      running: running ?? this.running,
      boundPort: boundPort ?? this.boundPort,
      lastError: clearError ? null : (lastError ?? this.lastError),
      auditLog: auditLog ?? this.auditLog,
    );
  }
}

class McpNotifier extends Notifier<McpRuntimeState> {
  final QuanClashMcpServer _server = QuanClashMcpServer();
  bool _initialized = false;
  bool _disposed = false;

  @override
  McpRuntimeState build() {
    if (!_initialized) {
      _initialized = true;
      _server.toolHandler = _handleTool;
      _server.onAudit = (_) {
        if (_disposed) return;
        state = state.copyWith(auditLog: _server.auditLog);
      };
      ref.onDispose(() {
        _disposed = true;
        unawaited(_server.stop());
      });
      if (system.isDesktop) {
        Future.microtask(_bootstrap);
      }
    }
    return McpRuntimeState(config: McpConfig.initial());
  }

  Future<File> _configFile() async {
    final home = await appPath.homeDirPath;
    return File(p.join(home, 'mcp_config.json'));
  }

  Future<void> _bootstrap() async {
    try {
      final file = await _configFile();
      if (await file.exists()) {
        final cfg = McpConfig.fromJson(
          jsonDecode(await file.readAsString()) as Map<String, dynamic>,
        );
        if (_disposed) return;
        state = state.copyWith(config: cfg);
        if (cfg.enabled) {
          await _startServer(cfg);
        }
      }
    } catch (_) {}
  }

  Future<void> _persist(McpConfig cfg) async {
    try {
      final file = await _configFile();
      await file.safeWriteAsString(jsonEncode(cfg.toJson()));
    } catch (_) {}
  }

  Future<void> _startServer(McpConfig cfg) async {
    try {
      final bound = await _server.start(
        port: cfg.port,
        token: cfg.token,
        allowWrite: cfg.allowWrite,
      );
      if (_disposed) {
        unawaited(_server.stop());
        return;
      }
      state = state.copyWith(
        running: true,
        boundPort: bound,
        clearError: true,
      );
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(running: false, boundPort: 0, lastError: '$e');
    }
  }

  Future<void> stopServer() async {
    await _server.stop();
    if (!_disposed) {
      state = state.copyWith(running: false, boundPort: 0);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final next = state.config.copyWith(enabled: enabled);
    state = state.copyWith(config: next, clearError: true);
    await _persist(next);
    if (enabled) {
      await _startServer(next);
    } else {
      await stopServer();
    }
  }

  Future<void> setAllowWrite(bool allowWrite) async {
    final next = state.config.copyWith(allowWrite: allowWrite);
    state = state.copyWith(config: next);
    _server.updateSecurity(token: next.token, allowWrite: next.allowWrite);
    await _persist(next);
  }

  Future<void> regenerateToken() async {
    final next = state.config.copyWith(token: McpConfig.generateToken());
    state = state.copyWith(config: next);
    _server.updateSecurity(token: next.token, allowWrite: next.allowWrite);
    await _persist(next);
  }

  Future<Map<String, dynamic>> _handleTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    switch (name) {
      case 'quanclash_get_status':
        final appSetting = ref.read(appSettingProvider);
        final patch = ref.read(patchClashConfigProvider);
        final profile = ref.read(currentProfileProvider);
        final coreStatus = ref.read(coreStatusProvider);
        final version = ref.read(coreRuntimeVersionProvider).value ?? '';
        final memoryBytes = await coreController.getMemory().catchError((_) => 0);
        return {
          'engine': appSetting.coreEngine.name,
          'version': version,
          'connected': coreStatus == CoreStatus.connected,
          'mode': patch.mode.name,
          'mixedPort': patch.mixedPort,
          'tunEnabled': patch.tun.enable,
          'memoryBytes': memoryBytes,
          'activeProfileName': profile?.label ?? '',
          'activeRoutingPackId': ref.read(smartRoutingProvider).activePackId,
        };

      case 'quanclash_list_proxies':
        final groups = ref.read(groupsProvider);
        final selectedMap = ref.read(selectedMapProvider);
        final defaultUrl = ref.read(appSettingProvider).testUrl;
        final delayMap = ref.read(delayDataSourceProvider);
        return {
          'groups': [
            for (final g in groups)
              {
                'name': g.name,
                'type': g.type.value,
                'now': selectedMap[g.name] ?? g.now ?? '',
                'hidden': g.hidden == true,
                'memberCount': g.all.length,
                'delayMs': delayMap[g.testUrl?.isNotEmpty == true
                    ? g.testUrl!
                    : defaultUrl]?[selectedMap[g.name] ?? g.now ?? ''],
              },
          ],
        };

      case 'quanclash_list_chains':
        final profile = ref.read(currentProfileProvider);
        var discovered = const <Map<String, dynamic>>[];
        if (profile != null) {
          try {
            final rawCfg = await coreController.getConfig(profile.id);
            final topo = analyzeSubscriptionTopology(rawCfg);
            discovered = [
              for (final c in topo.chains)
                {
                  'id': c.id,
                  'name': c.name,
                  'entryGroup': c.entryGroupName,
                  'exitGroup': c.exitGroupName,
                  'entryCount': c.entryMemberCount,
                  'exitCount': c.exitMemberCount,
                  'exitRequiresDialer': c.exitRequiresDialer,
                  'dualExitRuleCount': c.dualExitRuleCount,
                },
            ];
          } catch (_) {}
        }
        final custom = profile == null
            ? const <ProxyChain>[]
            : ref.read(profileProxyChainsProvider(profile.id));
        return {
          'discoveredSubscriptionChains': discovered,
          'customChains': [
            for (final c in custom)
              {
                'id': c.id,
                'name': c.groupName,
                'enabled': c.enabled,
                'entryMembers': c.entry.members,
                'exitMembers': c.exit.members,
                'failurePolicy': c.failurePolicy.name,
              },
          ],
        };

      case 'quanclash_list_routing_packs':
        final rs = await ref
            .read(smartRoutingProvider.notifier)
            .ensureInitialized();
        return {
          'activePackId': rs.activePackId,
          'official': [
            for (final p in rs.officialPacks)
              {'id': p.id, 'name': p.name, 'tier': p.tier},
          ],
          'community': [
            for (final p in rs.communityPacks)
              {'id': p.id, 'name': p.name, 'tier': p.tier, 'repo': p.repo ?? ''},
          ],
          'custom': [
            for (final p in rs.customPacks)
              {'id': p.id, 'name': p.name, 'source': p.source.wireValue},
          ],
          'autoDiscovered': [
            for (final p in rs.autoDiscoveredPacks)
              {
                'id': p.id,
                'name': p.name,
                'hasDualExitWarning': p.hasDualExitWarning,
                'dualExitCount': p.dualExitCount,
              },
          ],
        };

      case 'quanclash_get_diagnostics':
        final profile = ref.read(currentProfileProvider);
        var dns = <String, dynamic>{};
        try {
          final diag = await coreController.getDnsDiagnostic();
          dns = {
            'status': diag.status.name,
            'proxyBootstrap': diag.proxyBootstrap,
            'directQueries': diag.directQueries,
            'warnings': diag.warnings,
          };
        } catch (e) {
          dns = {'status': 'unavailable', 'error': '$e'};
        }
        var dualExitRuleCount = 0;
        if (profile != null) {
          try {
            final raw = await coreController.getConfig(profile.id);
            dualExitRuleCount = analyzeSubscriptionTopology(raw).dualExitRuleCount;
          } catch (_) {}
        }
        return {
          'dns': dns,
          'dualExitRuleCount': dualExitRuleCount,
        };

      case 'quanclash_list_connections':
        final query = ((args['query'] as String?) ?? '').trim().toLowerCase();
        final rawLimit = (args['limit'] as num?)?.toInt() ?? 50;
        final limit = rawLimit.clamp(1, 100);
        final conns = await coreController.getConnections().catchError(
          (_) => const <TrackerInfo>[],
        );
        final filtered = conns.where((c) {
          if (query.isEmpty) return true;
          return c.metadata.host.toLowerCase().contains(query) ||
              c.metadata.process.toLowerCase().contains(query);
        }).take(limit);
        return {
          'count': conns.length,
          'connections': [
            for (final c in filtered)
              {
                'host': c.metadata.host,
                'process': c.metadata.process,
                'network': c.metadata.network,
                'rule': c.rule,
                'chains': c.chains,
              },
          ],
        };

      case 'quanclash_test_delay':
        final proxyName = ((args['proxyName'] as String?) ?? '').trim();
        if (proxyName.isEmpty) {
          throw const McpToolFailure('proxyName is required');
        }
        final url = ref.read(appSettingProvider).testUrl;
        final delay = await coreController.getDelay(url, proxyName);
        return {
          'proxyName': proxyName,
          'delayMs': delay.value ?? -1,
        };

      case 'quanclash_switch_proxy':
        final groupName = ((args['groupName'] as String?) ?? '').trim();
        final proxyName = ((args['proxyName'] as String?) ?? '').trim();
        if (groupName.isEmpty || proxyName.isEmpty) {
          throw const McpToolFailure('groupName and proxyName are required');
        }
        ref
            .read(profilesActionProvider.notifier)
            .updateCurrentSelectedMap(groupName, proxyName);
        await ref
            .read(proxiesActionProvider.notifier)
            .changeProxy(groupName: groupName, proxyName: proxyName);
        return {'ok': true, 'groupName': groupName, 'proxyName': proxyName};

      case 'quanclash_switch_mode':
        final modeStr = ((args['mode'] as String?) ?? '').trim().toLowerCase();
        final mode = switch (modeStr) {
          'rule' => Mode.rule,
          'global' => Mode.global,
          'direct' => Mode.direct,
          _ => throw const McpToolFailure('mode must be rule, global, or direct'),
        };
        ref.read(setupActionProvider.notifier).changeMode(mode);
        return {'ok': true, 'mode': mode.name};

      case 'quanclash_activate_routing_pack':
        final packId = ((args['packId'] as String?) ?? '').trim();
        if (packId.isEmpty) {
          throw const McpToolFailure('packId is required');
        }
        final rs = await ref
            .read(smartRoutingProvider.notifier)
            .ensureInitialized();
        if (packId != followSubscriptionRoutingPackId &&
            !rs.allPacks.any((p) => p.id == packId)) {
          throw McpToolFailure('Unknown routing pack: $packId');
        }
        await ref.read(smartRoutingProvider.notifier).activatePack(packId);
        ref.read(setupActionProvider.notifier).applyProfileDebounce(force: true);
        return {'ok': true, 'activePackId': packId};

      case 'quanclash_add_custom_rule':
        final rule = ((args['rule'] as String?) ?? '').trim();
        if (rule.isEmpty || !rule.contains(',')) {
          throw const McpToolFailure('valid rule string is required');
        }
        final rs = await ref
            .read(smartRoutingProvider.notifier)
            .ensureInitialized();
        final active = rs.activePack;
        final RoutingPack target;
        if (active != null && active.isEditable) {
          target = active.copyWith(rawRules: [rule, ...active.rawRules]);
          await ref.read(smartRoutingProvider.notifier).saveCustomPack(target);
        } else {
          final base = active ??
              (rs.officialPacks.isNotEmpty
                  ? rs.officialPacks.first
                  : const RoutingPack(
                      id: 'mcp-base',
                      name: 'MCP 自定义规则',
                      source: RoutingPackSource.custom,
                    ));
          target = await ref
              .read(smartRoutingProvider.notifier)
              .forkPack(base, customName: '${base.name}（MCP）');
          final updated = target.copyWith(rawRules: [rule, ...target.rawRules]);
          await ref.read(smartRoutingProvider.notifier).saveCustomPack(updated);
          await ref.read(smartRoutingProvider.notifier).activatePack(updated.id);
        }
        ref.read(setupActionProvider.notifier).applyProfileDebounce(force: true);
        return {'ok': true, 'rule': rule};

      case 'quanclash_switch_core':
        final engineStr = ((args['engine'] as String?) ?? '').trim().toLowerCase();
        final engine = switch (engineStr) {
          'mihomo' => CoreEngine.mihomo,
          'seraph' => CoreEngine.seraph,
          _ => throw const McpToolFailure('engine must be mihomo or seraph'),
        };
        final ok = await ref
            .read(coreActionProvider.notifier)
            .switchCoreEngine(engine);
        return {'ok': ok, 'engine': engine.name};

      default:
        throw const McpToolFailure('Unknown tool');
    }
  }
}

final mcpProvider = NotifierProvider<McpNotifier, McpRuntimeState>(
  McpNotifier.new,
);
