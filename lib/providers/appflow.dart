import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:appflow/appflow.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:quanclash/common/common.dart';
import 'package:quanclash/core/core.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/action.dart';
import 'package:quanclash/providers/app.dart';
import 'package:quanclash/providers/config.dart';
import 'package:quanclash/providers/state.dart';

/// Abstraction over the Windows native capture plugin + Mihomo private listener
/// actions so provider tests can exercise multi-app concurrency, fail-closed
/// rollback, and lifecycle invalidation without spawning real processes.
abstract class AppFlowBackend {
  Future<List<AppFlowDiscoveredApp>> discoverInstalledApps();

  Future<List<AppFlowDiscoveredApp>> listRunningApps() async => const [];

  Future<int> launchApp(String path) async => 0;

  Future<AppFlowExecutableInspection> inspectExecutable(String path);

  Future<Uint8List?> getExecutableIcon(String path) async => null;

  Future<AppFlowCoreRulesSnapshot> setRules(List<AppFlowRuleSpec> rules) async {
    return const AppFlowCoreRulesSnapshot(
      coreActive: true,
      configEpoch: 0,
      rules: [],
    );
  }

  Future<AppFlowCoreRulesSnapshot> getRules() async {
    return const AppFlowCoreRulesSnapshot(
      coreActive: true,
      configEpoch: 0,
      rules: [],
    );
  }

  Future<AppFlowListenerGrant> openListener({
    required String sessionId,
    required String targetProxy,
  });

  Future<bool> closeListener({String sessionId = '', bool all = false});

  Future<AppFlowCoreListenersSnapshot> getListeners();

  Future<AppFlowStartResult> startNativeSession({
    required String sessionId,
    required String executablePath,
    required int socksPortV4,
    int socksPortV6 = 0,
    required String username,
    required String password,
    List<int> excludedPids = const [],
  });

  Future<bool> stopNativeSession(String sessionId);

  Future<bool> stopAllNativeSessions();

  Future<List<AppFlowNativeSnapshot>> getAllNativeSessions();

  int? get coreProcessPid;
}

class DefaultAppFlowBackend implements AppFlowBackend {
  const DefaultAppFlowBackend();

  @override
  Future<List<AppFlowDiscoveredApp>> discoverInstalledApps() async {
    final client = appFlowClient;
    if (client == null) return const [];
    return client.discoverInstalledApps();
  }

  @override
  Future<List<AppFlowDiscoveredApp>> listRunningApps() async {
    final client = appFlowClient;
    if (client == null) return const [];
    return client.listRunningApps();
  }

  @override
  Future<int> launchApp(String path) async {
    final client = appFlowClient;
    if (client == null || path.trim().isEmpty) return 0;
    return client.launchApp(path);
  }

  @override
  Future<AppFlowCoreRulesSnapshot> setRules(List<AppFlowRuleSpec> rules) {
    return coreController.setAppFlowRules(rules);
  }

  @override
  Future<AppFlowCoreRulesSnapshot> getRules() {
    return coreController.getAppFlowRules();
  }

  @override
  Future<AppFlowExecutableInspection> inspectExecutable(String path) async {
    final client = appFlowClient;
    if (client == null) {
      return const AppFlowExecutableInspection(
        exists: false,
        supportedX64: false,
        arch: 'unknown',
        canonicalPath: '',
        displayName: '',
        errorCode: 'platform_unsupported',
      );
    }
    return client.inspectExecutable(path);
  }

  @override
  Future<Uint8List?> getExecutableIcon(String path) async {
    final client = appFlowClient;
    if (client == null || path.trim().isEmpty) return null;
    try {
      return await client.getExecutableIcon(path);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AppFlowListenerGrant> openListener({
    required String sessionId,
    required String targetProxy,
  }) {
    return coreController.openAppFlowListener(
      sessionId: sessionId,
      targetProxy: targetProxy,
    );
  }

  @override
  Future<bool> closeListener({String sessionId = '', bool all = false}) {
    return coreController.closeAppFlowListener(sessionId: sessionId, all: all);
  }

  @override
  Future<AppFlowCoreListenersSnapshot> getListeners() {
    return coreController.getAppFlowListeners();
  }

  @override
  Future<AppFlowStartResult> startNativeSession({
    required String sessionId,
    required String executablePath,
    required int socksPortV4,
    int socksPortV6 = 0,
    required String username,
    required String password,
    List<int> excludedPids = const [],
  }) async {
    final client = appFlowClient;
    if (client == null) {
      return AppFlowStartResult(
        ok: false,
        snapshot: AppFlowNativeSnapshot(
          sessionId: sessionId,
          status: 'failed',
          errorStage: 'platform',
          errorCode: 'platform_unsupported',
          errorMessage: 'AppFlow is only supported on Windows desktop.',
        ),
      );
    }
    return client.startSession(
      sessionId: sessionId,
      executablePath: executablePath,
      socksPortV4: socksPortV4,
      socksPortV6: socksPortV6,
      username: username,
      password: password,
      excludedPids: excludedPids,
    );
  }

  @override
  Future<bool> stopNativeSession(String sessionId) async {
    final client = appFlowClient;
    if (client == null) return false;
    return client.stopSession(sessionId);
  }

  @override
  Future<bool> stopAllNativeSessions() async {
    final client = appFlowClient;
    if (client == null) return false;
    return client.stopAllSessions();
  }

  @override
  Future<List<AppFlowNativeSnapshot>> getAllNativeSessions() async {
    final client = appFlowClient;
    if (client == null) return const [];
    return client.getAllSessions();
  }

  @override
  int? get coreProcessPid => coreController.coreProcessPid;
}

enum AppFlowEngineMode { windowsHook, macosTunRules }

final appFlowEngineModeProvider = Provider<AppFlowEngineMode>((ref) {
  final backend = ref.watch(appFlowBackendProvider);
  if (backend is DefaultAppFlowBackend && system.isMacOS) {
    return AppFlowEngineMode.macosTunRules;
  }
  return AppFlowEngineMode.windowsHook;
});

final appFlowBackendProvider = Provider<AppFlowBackend>((ref) {
  return const DefaultAppFlowBackend();
});

/// Cached original Windows executable PNG icons keyed by normalized path.
final appFlowExecutableIconProvider = FutureProvider.family<Uint8List?, String>(
  (ref, executablePath) async {
    final trimmed = executablePath.trim();
    if (trimmed.isEmpty) return null;
    final backend = ref.watch(appFlowBackendProvider);
    final bytes = await backend.getExecutableIcon(trimmed);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes;
  },
);

/// Configured per-app entries persisted in local preferences.
class AppFlowAppsNotifier extends Notifier<List<AppFlowApp>> {
  @override
  List<AppFlowApp> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    final raw = await preferences.getAppFlowApps();
    if (raw == null || !ref.mounted) return;
    final parsed = <AppFlowApp>[];
    final seenPaths = <String>{};
    for (final entry in raw) {
      final app = AppFlowApp.fromJson(entry);
      if (app == null) continue;
      final normalized = _normalizePath(app.executablePath);
      if (seenPaths.add(normalized)) {
        parsed.add(app);
      }
    }
    // Preserve any items added before async load completed.
    if (state.isNotEmpty) {
      for (final existing in state) {
        final normalized = _normalizePath(existing.executablePath);
        if (seenPaths.add(normalized)) {
          parsed.insert(0, existing);
        }
      }
    }
    state = List.unmodifiable(parsed);
    if (system.isMacOS && parsed.any((a) => a.enabled)) {
      Future.microtask(() {
        if (ref.mounted) {
          ref.read(appFlowSessionsProvider.notifier).syncMacRules();
        }
      });
    }
  }

  String _normalizePath(String path) {
    final trimmed = path.trim();
    if (Platform.isWindows) {
      return p.windows.normalize(trimmed).toLowerCase();
    }
    return p.posix.normalize(trimmed);
  }

  void _persist() {
    preferences.saveAppFlowApps(state.map((e) => e.toJson()).toList());
  }

  AppFlowApp? findById(String id) {
    for (final item in state) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Adds an application or returns the existing entry if its executable path
  /// is already registered.
  AppFlowApp addOrSelect({
    required String name,
    required String executablePath,
    String? targetProxy,
  }) {
    final normalized = _normalizePath(executablePath);
    for (final existing in state) {
      if (_normalizePath(existing.executablePath) == normalized) {
        return existing;
      }
    }
    final trimmedName = name.trim().isEmpty
        ? (Platform.isWindows
              ? p.windows.basenameWithoutExtension(executablePath)
              : p.posix.basenameWithoutExtension(executablePath))
        : name.trim();
    final created = AppFlowApp(
      id: 'app_${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(9999)}',
      name: trimmedName,
      executablePath: executablePath.trim(),
      targetProxy: targetProxy,
      colorValue: AppFlowApp.defaultColorForName(trimmedName),
    );
    state = List.unmodifiable([created, ...state]);
    _persist();
    return created;
  }

  void setTargetProxy(String appId, String targetProxy, {bool? enabled}) {
    final trimmed = targetProxy.trim();
    if (trimmed.isEmpty) return;
    state = List.unmodifiable([
      for (final item in state)
        if (item.id == appId)
          item.copyWith(targetProxy: trimmed, enabled: enabled ?? item.enabled)
        else
          item,
    ]);
    _persist();
  }

  void setEnabled(String appId, bool enabled) {
    state = List.unmodifiable([
      for (final item in state)
        if (item.id == appId) item.copyWith(enabled: enabled) else item,
    ]);
    _persist();
  }

  void setAllEnabled(bool enabled) {
    state = List.unmodifiable([
      for (final item in state) item.copyWith(enabled: enabled),
    ]);
    _persist();
  }

  void removeApp(String appId) {
    state = List.unmodifiable(state.where((item) => item.id != appId));
    _persist();
  }
}

final appFlowAppsProvider =
    NotifierProvider<AppFlowAppsNotifier, List<AppFlowApp>>(
      AppFlowAppsNotifier.new,
    );

class AppFlowSelectedAppIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? appId) {
    state = appId;
  }
}

final appFlowSelectedAppIdProvider =
    NotifierProvider<AppFlowSelectedAppIdNotifier, String?>(
      AppFlowSelectedAppIdNotifier.new,
    );

/// Live Mihomo egress options derived exclusively from the active Mihomo
/// configuration (groups, built-in DIRECT/REJECT, and concrete proxy nodes).
final appFlowTargetsProvider = Provider<List<AppFlowTargetOption>>((ref) {
  final groups = ref.watch(groupsProvider);
  final delayMap = ref.watch(delayDataSourceProvider);
  final defaultTestUrlVal = ref.watch(
    appSettingProvider.select((state) => state.testUrl),
  );

  final options = <AppFlowTargetOption>[];
  final groupNames = <String>{};
  final seenNodes = <String>{};

  for (final group in groups) {
    if (group.name == GroupName.GLOBAL.name || group.hidden == true) {
      continue;
    }
    groupNames.add(group.name);
    final nowLabel = group.now != null && group.now!.isNotEmpty
        ? '${group.type.value} · ${group.now}'
        : group.type.value;
    options.add(
      AppFlowTargetOption(
        name: group.name,
        kind: AppFlowTargetKind.group,
        subtitle: nowLabel,
      ),
    );
  }

  options.add(
    const AppFlowTargetOption(
      name: 'DIRECT',
      kind: AppFlowTargetKind.direct,
      subtitle: 'DIRECT',
    ),
  );
  options.add(
    const AppFlowTargetOption(
      name: 'REJECT',
      kind: AppFlowTargetKind.reject,
      subtitle: 'REJECT',
    ),
  );

  const builtInReserved = {'DIRECT', 'REJECT', 'COMPATIBLE', 'PASS', 'GLOBAL'};

  for (final group in groups) {
    final testUrl = (group.testUrl != null && group.testUrl!.isNotEmpty)
        ? group.testUrl!
        : defaultTestUrlVal;
    for (final proxy in group.all) {
      if (groupNames.contains(proxy.name) ||
          builtInReserved.contains(proxy.name.toUpperCase()) ||
          !seenNodes.add(proxy.name)) {
        continue;
      }
      final delay =
          delayMap[testUrl]?[proxy.name] ??
          delayMap[defaultTestUrlVal]?[proxy.name];
      options.add(
        AppFlowTargetOption(
          name: proxy.name,
          kind: AppFlowTargetKind.node,
          subtitle: proxy.type,
          delay: delay,
        ),
      );
    }
  }

  return List.unmodifiable(options);
});

/// Concurrent multi-app session controller. Multiple applications may run
/// simultaneously, each with its own isolated loopback Mihomo SOCKS5 inbound
/// and Windows Job Object / hook session.
class AppFlowSessionsNotifier
    extends Notifier<Map<String, AppFlowSessionState>> {
  Timer? _pollTimer;
  bool _reconciling = false;
  int _sessionCounter = 0;
  final Map<String, int> _lastLoggedEventSeq = {};
  final Map<String, int> _lastUncoveredUdp = {};

  String _appLabel(String appId) {
    final app = ref.read(appFlowAppsProvider.notifier).findById(appId);
    return app?.name ?? appId;
  }

  void _logEvent(
    String appId,
    String message, {
    LogLevel level = LogLevel.info,
  }) {
    final name = _appLabel(appId);
    commonPrint.log('[AppFlow][$name] $message', logLevel: level);
  }

  void _flushNativeEvents(String appId, AppFlowNativeSnapshot snap) {
    final sid = snap.sessionId;
    if (sid.isEmpty) return;
    var lastSeq = _lastLoggedEventSeq[sid] ?? 0;
    for (final ev in snap.recentEvents) {
      if (ev.seq <= lastSeq || ev.message.isEmpty) continue;
      final level = switch (ev.level) {
        'error' => LogLevel.error,
        'warning' => LogLevel.warning,
        _ => LogLevel.info,
      };
      _logEvent(appId, ev.message, level: level);
      lastSeq = ev.seq;
    }
    _lastLoggedEventSeq[sid] = lastSeq;

    final prevUdp = _lastUncoveredUdp[sid] ?? 0;
    if (snap.uncoveredUdpCount > prevUdp) {
      final delta = snap.uncoveredUdpCount - prevUdp;
      _logEvent(
        appId,
        'uncovered UDP/QUIC +$delta (total=${snap.uncoveredUdpCount})',
        level: LogLevel.warning,
      );
      _lastUncoveredUdp[sid] = snap.uncoveredUdpCount;
    }
  }

  @override
  Map<String, AppFlowSessionState> build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _pollTimer = null;
    });
    return const {};
  }

  AppFlowSessionState stateFor(String appId) {
    return state[appId] ?? AppFlowSessionState(appId: appId);
  }

  String _nextSessionId() {
    _sessionCounter++;
    final rand = Random().nextInt(0xFFFF).toRadixString(16).padLeft(4, '0');
    return 'af_${DateTime.now().millisecondsSinceEpoch}_${_sessionCounter}_$rand';
  }

  void _put(AppFlowSessionState next) {
    if (!ref.mounted) return;
    state = Map.unmodifiable({...state, next.appId: next});
    _syncPollTimer();
  }

  void _syncPollTimer() {
    final hasActive = state.values.any((s) => s.isRunning);
    if (hasActive && _pollTimer == null) {
      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 1500),
        (_) => reconcile(),
      );
    } else if (!hasActive && _pollTimer != null) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> startApp(String appId) async {
    final app = ref.read(appFlowAppsProvider.notifier).findById(appId);
    if (app == null) return;

    final current = stateFor(appId);
    if (current.isLive) return;

    final targetProxy = app.targetProxy?.trim() ?? '';
    if (targetProxy.isEmpty) {
      _put(
        AppFlowSessionState(
          appId: appId,
          status: AppFlowSessionStatus.failed,
          errorStage: 'validate',
          errorCode: 'target_unselected',
          errorMessage: 'No Mihomo egress selected.',
        ),
      );
      return;
    }

    final coreStatus = ref.read(coreStatusProvider);
    final isCoreInit = ref.read(initProvider);
    if (coreStatus != CoreStatus.connected || !isCoreInit) {
      _put(
        AppFlowSessionState(
          appId: appId,
          status: AppFlowSessionStatus.failed,
          errorStage: 'core',
          errorCode: 'core_not_running',
          errorMessage: 'Mihomo core is not running.',
        ),
      );
      return;
    }

    final availableTargets = ref.read(appFlowTargetsProvider);
    final targetExists = availableTargets.any((t) => t.name == targetProxy);
    if (!targetExists) {
      _put(
        AppFlowSessionState(
          appId: appId,
          status: AppFlowSessionStatus.failed,
          errorStage: 'validate',
          errorCode: 'target_missing',
          errorMessage: 'Selected Mihomo egress does not exist in active profile.',
        ),
      );
      return;
    }

    final sessionId = _nextSessionId();
    _put(
      AppFlowSessionState(
        appId: appId,
        sessionId: sessionId,
        status: AppFlowSessionStatus.starting,
        activeTargetProxy: targetProxy,
      ),
    );

    final backend = ref.read(appFlowBackendProvider);

    if (ref.read(appFlowEngineModeProvider) == AppFlowEngineMode.macosTunRules) {
      await _startMacRuleSession(
        backend: backend,
        app: app,
        sessionId: sessionId,
        targetProxy: targetProxy,
      );
      return;
    }

    AppFlowListenerGrant? grant;

    try {
      grant = await backend.openListener(
        sessionId: sessionId,
        targetProxy: targetProxy,
      );
    } catch (e) {
      final errCode = _mapCoreErrorCode(e.toString());
      _logEvent(
        appId,
        'start failed stage=open_listener code=$errCode target=$targetProxy',
        level: LogLevel.error,
      );
      _put(
        AppFlowSessionState(
          appId: appId,
          sessionId: sessionId,
          status: AppFlowSessionStatus.failed,
          activeTargetProxy: targetProxy,
          errorStage: 'open_listener',
          errorCode: errCode,
          errorMessage: e.toString(),
        ),
      );
      return;
    }

    final excludedPids = <int>[
      pid,
      if (backend.coreProcessPid != null && backend.coreProcessPid! > 0)
        backend.coreProcessPid!,
    ];

    AppFlowStartResult startResult;
    try {
      startResult = await backend.startNativeSession(
        sessionId: sessionId,
        executablePath: app.executablePath,
        socksPortV4: grant.portV4,
        socksPortV6: grant.portV6,
        username: grant.username,
        password: grant.password,
        excludedPids: excludedPids,
      );
    } catch (e) {
      await _safeCloseListener(backend, sessionId);
      _put(
        AppFlowSessionState(
          appId: appId,
          sessionId: sessionId,
          status: AppFlowSessionStatus.failed,
          activeTargetProxy: targetProxy,
          errorStage: 'launch',
          errorCode: 'platform_error',
          errorMessage: e.toString(),
        ),
      );
      return;
    }

    if (!startResult.ok) {
      await _safeCloseListener(backend, sessionId);
      final snap = startResult.snapshot;
      _flushNativeEvents(appId, snap);
      _logEvent(
        appId,
        'start failed stage=${snap.errorStage} code=${snap.errorCode} (${snap.errorMessage})',
        level: LogLevel.error,
      );
      _put(
        AppFlowSessionState(
          appId: appId,
          sessionId: sessionId,
          status: AppFlowSessionStatus.failed,
          activeTargetProxy: targetProxy,
          errorStage: snap.errorStage,
          errorCode: snap.errorCode,
          errorMessage: snap.errorMessage,
        ),
      );
      return;
    }

    final snap = startResult.snapshot;
    final nextStatus = _mapNativeStatus(snap);
    _logEvent(
      appId,
      'started pid=${snap.rootPid} -> $targetProxy (socks5 ${grant.listenAddr}:${grant.portV4})',
    );
    _flushNativeEvents(appId, snap);
    _put(
      AppFlowSessionState(
        appId: appId,
        sessionId: sessionId,
        status: nextStatus,
        activeTargetProxy: targetProxy,
        rootPid: snap.rootPid,
        rootAlive: snap.rootAlive,
        managedProcessCount: snap.managedProcessCount,
        proxiedTcpCount: snap.proxiedTcpCount,
        blockedTcpCount: snap.blockedTcpCount,
        uncoveredUdpCount: snap.uncoveredUdpCount,
        managedChildCount: snap.managedChildCount,
        failedChildCount: snap.failedChildCount,
        startedAt: DateTime.now(),
        coverageNote: snap.coverageNote,
        configEpoch: grant.configEpoch,
      ),
    );
  }

  Future<void> stopApp(String appId) async {
    final current = stateFor(appId);
    if (!current.isLive && current.sessionId.isEmpty) {
      _put(AppFlowSessionState(appId: appId));
      return;
    }

    final sessionId = current.sessionId;
    _put(current.copyWith(status: AppFlowSessionStatus.stopping));

    final backend = ref.read(appFlowBackendProvider);
    if (ref.read(appFlowEngineModeProvider) == AppFlowEngineMode.macosTunRules) {
      ref.read(appFlowAppsProvider.notifier).setEnabled(appId, false);
      final remaining = Map<String, AppFlowSessionState>.from(state)
        ..[appId] = AppFlowSessionState(appId: appId);
      await _syncMacRulesToCore(backend, remaining);
      _logEvent(
        appId,
        'macOS rule disabled (proxied=${current.proxiedTcpCount + current.uncoveredUdpCount})',
      );
      _put(AppFlowSessionState(appId: appId));
      return;
    }

    if (sessionId.isNotEmpty) {
      try {
        await backend.stopNativeSession(sessionId);
      } catch (_) {}
      await _safeCloseListener(backend, sessionId);
      _lastLoggedEventSeq.remove(sessionId);
      _lastUncoveredUdp.remove(sessionId);
      _logEvent(
        appId,
        'stopped (managed=${current.managedProcessCount}, proxied=${current.proxiedTcpCount})',
      );
    }

    _put(AppFlowSessionState(appId: appId));
  }

  Future<void> stopAll() async {
    final liveIds = state.values
        .where((s) => s.isLive)
        .map((s) => s.appId)
        .toList();
    if (liveIds.isEmpty) return;

    final stoppingMap = Map<String, AppFlowSessionState>.from(state);
    for (final appId in liveIds) {
      stoppingMap[appId] = stoppingMap[appId]!.copyWith(
        status: AppFlowSessionStatus.stopping,
      );
    }
    if (ref.mounted) {
      state = Map.unmodifiable(stoppingMap);
    }

    final backend = ref.read(appFlowBackendProvider);
    if (ref.read(appFlowEngineModeProvider) == AppFlowEngineMode.macosTunRules) {
      ref.read(appFlowAppsProvider.notifier).setAllEnabled(false);
      try {
        await backend.setRules(const []);
      } catch (_) {}
    } else {
      try {
        await backend.stopAllNativeSessions();
      } catch (_) {}
      try {
        await backend.closeListener(all: true);
      } catch (_) {}
    }

    if (!ref.mounted) return;
    final resetMap = Map<String, AppFlowSessionState>.from(state);
    for (final appId in liveIds) {
      resetMap[appId] = AppFlowSessionState(appId: appId);
    }
    state = Map.unmodifiable(resetMap);
    _syncPollTimer();
  }

  /// Called when Mihomo core disconnects, crashes, or restarts. Immediately
  /// stops native capture and transitions live sessions out of active state so
  /// the UI never claims protection while the route is unavailable.
  Future<void> handleCoreDisconnected() async {
    final liveEntries = state.values.where((s) => s.isLive).toList();
    if (liveEntries.isEmpty) return;

    final isMacRules =
        ref.read(appFlowEngineModeProvider) == AppFlowEngineMode.macosTunRules;
    final backend = ref.read(appFlowBackendProvider);
    if (!isMacRules) {
      try {
        await backend.stopAllNativeSessions();
      } catch (_) {}
    }

    if (!ref.mounted) return;
    final updated = Map<String, AppFlowSessionState>.from(state);
    for (final entry in liveEntries) {
      if (isMacRules) {
        // Keep enabled flags on AppFlowApp so syncMacRules() seamlessly
        // re-arms rules right after core restart / TUN authorization.
        updated[entry.appId] = AppFlowSessionState(
          appId: entry.appId,
          activeTargetProxy: entry.activeTargetProxy,
        );
      } else {
        updated[entry.appId] = entry.copyWith(
          status: AppFlowSessionStatus.failed,
          rootAlive: false,
          managedProcessCount: 0,
          errorStage: 'core',
          errorCode: 'core_disconnected',
          errorMessage: 'Mihomo core stopped or restarted; session terminated.',
        );
      }
    }
    state = Map.unmodifiable(updated);
    _syncPollTimer();
  }

  /// Periodic and post-reload reconciliation between live native sessions and
  /// active Mihomo private loopback listeners.
  Future<void> reconcile() async {
    if (_reconciling || !ref.mounted) return;
    final runningSessions = state.values.where((s) => s.isRunning).toList();
    if (runningSessions.isEmpty) {
      _syncPollTimer();
      return;
    }
    _reconciling = true;
    try {
      final backend = ref.read(appFlowBackendProvider);
      if (ref.read(appFlowEngineModeProvider) == AppFlowEngineMode.macosTunRules) {
        await _reconcileMacRules(backend, runningSessions);
        return;
      }
      AppFlowCoreListenersSnapshot? coreSnap;
      try {
        coreSnap = await backend.getListeners();
      } catch (_) {
        await handleCoreDisconnected();
        return;
      }

      if (!coreSnap.coreActive) {
        await handleCoreDisconnected();
        return;
      }

      final coreBySession = <String, AppFlowCoreListenerStatus>{
        for (final item in coreSnap.listeners) item.sessionId: item,
      };

      final nativeList = await backend.getAllNativeSessions();
      final nativeBySession = <String, AppFlowNativeSnapshot>{
        for (final item in nativeList) item.sessionId: item,
      };

      if (!ref.mounted) return;
      final nextState = Map<String, AppFlowSessionState>.from(state);

      for (final current in runningSessions) {
        final sid = current.sessionId;
        final coreListener = coreBySession[sid];
        final nativeSnap = nativeBySession[sid];

        // 1. Check whether Mihomo listener disappeared or target was deleted.
        if (coreListener == null || !coreListener.active) {
          final reason = coreListener?.invalidReason.isNotEmpty == true
              ? coreListener!.invalidReason
              : 'listener_lost';
          _logEvent(
            current.appId,
            'route interrupted reason=$reason; terminating managed process tree',
            level: LogLevel.error,
          );
          try {
            await backend.stopNativeSession(sid);
          } catch (_) {}
          await _safeCloseListener(backend, sid);
          _lastLoggedEventSeq.remove(sid);
          _lastUncoveredUdp.remove(sid);
          nextState[current.appId] = current.copyWith(
            status: AppFlowSessionStatus.failed,
            rootAlive: false,
            managedProcessCount: 0,
            errorStage: 'route',
            errorCode: reason,
            errorMessage: reason == 'target_missing'
                ? 'Selected Mihomo egress was removed after profile reload.'
                : 'Private loopback Mihomo listener is no longer active.',
          );
          continue;
        }

        // 2. Check whether the owned process tree exited completely.
        if (nativeSnap == null ||
            nativeSnap.exitedNaturally ||
            nativeSnap.status == 'stopped') {
          if (nativeSnap != null) {
            _flushNativeEvents(current.appId, nativeSnap);
          }
          _logEvent(
            current.appId,
            'exited naturally (proxied=${current.proxiedTcpCount})',
          );
          try {
            await backend.stopNativeSession(sid);
          } catch (_) {}
          await _safeCloseListener(backend, sid);
          _lastLoggedEventSeq.remove(sid);
          _lastUncoveredUdp.remove(sid);
          nextState[current.appId] = AppFlowSessionState(appId: current.appId);
          continue;
        }

        // 3. Refresh live metrics and coverage status.
        _flushNativeEvents(current.appId, nativeSnap);
        nextState[current.appId] = current.copyWith(
          status: _mapNativeStatus(nativeSnap),
          rootPid: nativeSnap.rootPid,
          rootAlive: nativeSnap.rootAlive,
          managedProcessCount: nativeSnap.managedProcessCount,
          proxiedTcpCount: nativeSnap.proxiedTcpCount,
          blockedTcpCount: nativeSnap.blockedTcpCount,
          uncoveredUdpCount: nativeSnap.uncoveredUdpCount,
          managedChildCount: nativeSnap.managedChildCount,
          failedChildCount: nativeSnap.failedChildCount,
          coverageNote: nativeSnap.coverageNote,
          configEpoch: coreSnap.configEpoch,
        );
      }

      if (ref.mounted) {
        state = Map.unmodifiable(nextState);
        _syncPollTimer();
      }
    } finally {
      _reconciling = false;
    }
  }

  Future<void> _safeCloseListener(
    AppFlowBackend backend,
    String sessionId,
  ) async {
    try {
      await backend.closeListener(sessionId: sessionId);
    } catch (_) {}
  }

  AppFlowSessionStatus _mapNativeStatus(AppFlowNativeSnapshot snap) {
    return switch (snap.status) {
      'active' => AppFlowSessionStatus.active,
      'partial' => AppFlowSessionStatus.partial,
      'failed' => AppFlowSessionStatus.failed,
      _ => AppFlowSessionStatus.stopped,
    };
  }

  String _mapCoreErrorCode(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('target missing')) return 'target_missing';
    if (lower.contains('core inactive')) return 'core_not_running';
    if (lower.contains('limit reached')) return 'listener_limit_reached';
    return 'listener_open_failed';
  }

  // ---------------------------------------------------------------------------
  // macOS TUN / utun dynamic process-tree AppFlow orchestration
  // ---------------------------------------------------------------------------

  Future<void> launchApp(String appId) async {
    final app = ref.read(appFlowAppsProvider.notifier).findById(appId);
    if (app == null) return;
    final backend = ref.read(appFlowBackendProvider);
    await backend.launchApp(app.executablePath);
  }

  String _extractMacBundlePath(String rawPath) {
    final lower = rawPath.toLowerCase();
    if (lower.endsWith('.app')) return rawPath;
    final idx = lower.indexOf('.app/');
    if (idx >= 0) return rawPath.substring(0, idx + 4);
    return '';
  }

  List<AppFlowRuleSpec> _buildMacRuleSpecs(
    Map<String, AppFlowSessionState> sessions,
  ) {
    final apps = ref.read(appFlowAppsProvider);
    final byId = {for (final a in apps) a.id: a};
    final specs = <AppFlowRuleSpec>[];
    for (final entry in sessions.values) {
      if (!entry.isLive && entry.status != AppFlowSessionStatus.starting) {
        continue;
      }
      final app = byId[entry.appId];
      if (app == null || entry.sessionId.isEmpty) continue;
      final activeTarget = entry.activeTargetProxy?.trim() ?? '';
      final target = activeTarget.isNotEmpty
          ? activeTarget
          : (app.targetProxy?.trim() ?? '');
      if (target.isEmpty) continue;
      specs.add(
        AppFlowRuleSpec(
          sessionId: entry.sessionId,
          appName: app.name,
          bundlePath: _extractMacBundlePath(app.executablePath),
          executablePath: app.executablePath,
          targetProxy: target,
          includeChildren: true,
          enabled: true,
        ),
      );
    }
    return specs;
  }

  Future<AppFlowCoreRulesSnapshot?> _syncMacRulesToCore(
    AppFlowBackend backend,
    Map<String, AppFlowSessionState> targetSessions,
  ) async {
    try {
      return await backend.setRules(_buildMacRuleSpecs(targetSessions));
    } catch (_) {
      return null;
    }
  }

  Future<void> _startMacRuleSession({
    required AppFlowBackend backend,
    required AppFlowApp app,
    required String sessionId,
    required String targetProxy,
  }) async {
    ref.read(appFlowAppsProvider.notifier).setEnabled(app.id, true);
    final tunEnabled = ref.read(patchClashConfigProvider).tun.enable;
    final provisional = AppFlowSessionState(
      appId: app.id,
      sessionId: sessionId,
      status: tunEnabled
          ? AppFlowSessionStatus.active
          : AppFlowSessionStatus.partial,
      activeTargetProxy: targetProxy,
      rootAlive: true,
      managedProcessCount: 1,
      startedAt: DateTime.now(),
      coverageNote: tunEnabled ? 'VIF utun' : 'System Proxy',
    );
    final nextMap = Map<String, AppFlowSessionState>.from(state)
      ..[app.id] = provisional;

    AppFlowCoreRulesSnapshot snap;
    try {
      snap = await backend.setRules(_buildMacRuleSpecs(nextMap));
    } catch (e) {
      final errCode = _mapCoreErrorCode(e.toString());
      _logEvent(
        app.id,
        'macOS rule push failed code=$errCode target=$targetProxy',
        level: LogLevel.error,
      );
      _put(
        AppFlowSessionState(
          appId: app.id,
          sessionId: sessionId,
          status: AppFlowSessionStatus.failed,
          activeTargetProxy: targetProxy,
          errorStage: 'set_rules',
          errorCode: errCode,
          errorMessage: e.toString(),
        ),
      );
      return;
    }

    final ruleStatus = snap.rules.cast<AppFlowCoreRuleStatus?>().firstWhere(
      (r) => r?.sessionId == sessionId,
      orElse: () => null,
    );
    if (ruleStatus == null || !ruleStatus.active) {
      final reason = ruleStatus?.invalidReason.isNotEmpty == true
          ? ruleStatus!.invalidReason
          : 'target_missing';
      _put(
        AppFlowSessionState(
          appId: app.id,
          sessionId: sessionId,
          status: AppFlowSessionStatus.failed,
          activeTargetProxy: targetProxy,
          errorStage: 'route',
          errorCode: reason,
          errorMessage: 'Selected Mihomo egress is unavailable.',
        ),
      );
      return;
    }

    _logEvent(
      app.id,
      'macOS AppFlow rule active -> $targetProxy (tun=${tunEnabled ? "on" : "armed"})',
    );
    _put(provisional.copyWith(configEpoch: snap.configEpoch));
  }

  /// One-click macOS activation: binds target proxy, marks enabled, ensures
  /// core listener + Rule mode + VIF (utun) are running so AppFlow actually
  /// routes the app even when System Proxy is OFF.
  Future<void> activateMacApp(
    String appId, {
    String? targetProxy,
    bool ensureVif = true,
  }) async {
    final appsNotifier = ref.read(appFlowAppsProvider.notifier);
    final app = appsNotifier.findById(appId);
    if (app == null) return;

    final effectiveTarget = (targetProxy ?? app.targetProxy ?? '').trim();
    if (effectiveTarget.isEmpty) return;

    appsNotifier.setTargetProxy(appId, effectiveTarget, enabled: true);

    // Ensure Mihomo is in Rule mode so priority-0 AppFlow router runs.
    final clashConfig = ref.read(patchClashConfigProvider);
    if (clashConfig.mode != Mode.rule) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((s) => s.copyWith(mode: Mode.rule));
    }

    // Start core listener if stopped so utun / proxy routing takes effect
    // even when System Proxy is disabled.
    if (!ref.read(isStartProvider)) {
      await ref.read(setupActionProvider.notifier).updateStatus(true);
    }

    // Enable macOS VIF (utun) automatically when requested so traffic doesn't
    // bypass AppFlow when System Proxy is off.
    if (ensureVif && !ref.read(patchClashConfigProvider).tun.enable) {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((s) => s.copyWith.tun(enable: true));
    }

    // Push immediately (and if VIF triggers core restart, syncMacRules will
    // automatically re-arm right after the new root core comes online).
    await syncMacRules();
  }

  /// Re-syncs all enabled macOS AppFlow rules from persisted AppFlowApp state
  /// to the Go Mihomo core. Safe to call after startup, profile reload, or
  /// TUN authorization restart.
  Future<void> syncMacRules() async {
    if (!ref.mounted) return;
    if (ref.read(appFlowEngineModeProvider) != AppFlowEngineMode.macosTunRules) {
      return;
    }
    final coreStatus = ref.read(coreStatusProvider);
    final isCoreInit = ref.read(initProvider);
    if (coreStatus != CoreStatus.connected || !isCoreInit) {
      return;
    }

    final apps = ref.read(appFlowAppsProvider);
    final tunEnabled =
        ref.read(patchClashConfigProvider).tun.enable &&
        ref.read(realTunEnableProvider);
    final nextMap = <String, AppFlowSessionState>{};
    final specs = <AppFlowRuleSpec>[];

    for (final app in apps) {
      final target = app.targetProxy?.trim() ?? '';
      if (!app.enabled || target.isEmpty) {
        nextMap[app.id] = AppFlowSessionState(appId: app.id);
        continue;
      }
      final prev = state[app.id];
      final sid = (prev != null && prev.sessionId.isNotEmpty)
          ? prev.sessionId
          : _nextSessionId();
      specs.add(
        AppFlowRuleSpec(
          sessionId: sid,
          appName: app.name,
          bundlePath: _extractMacBundlePath(app.executablePath),
          executablePath: app.executablePath,
          targetProxy: target,
          includeChildren: true,
          enabled: true,
        ),
      );
      nextMap[app.id] = AppFlowSessionState(
        appId: app.id,
        sessionId: sid,
        status: tunEnabled
            ? AppFlowSessionStatus.active
            : AppFlowSessionStatus.partial,
        activeTargetProxy: target,
        rootAlive: true,
        managedProcessCount: 1,
        proxiedTcpCount: prev?.proxiedTcpCount ?? 0,
        startedAt: prev?.startedAt ?? DateTime.now(),
        coverageNote: tunEnabled ? 'VIF utun' : 'System Proxy',
      );
    }

    final backend = ref.read(appFlowBackendProvider);
    try {
      final snap = await backend.setRules(specs);
      if (!ref.mounted) return;
      final bySession = {for (final r in snap.rules) r.sessionId: r};
      for (final app in apps) {
        final entry = nextMap[app.id];
        if (entry == null || entry.sessionId.isEmpty) continue;
        final r = bySession[entry.sessionId];
        if (r == null || !r.active) {
          nextMap[app.id] = entry.copyWith(
            status: AppFlowSessionStatus.failed,
            rootAlive: false,
            errorStage: 'route',
            errorCode: r?.invalidReason.isNotEmpty == true
                ? r!.invalidReason
                : 'target_missing',
            errorMessage: _safeMacL10n(
              (l10n) => l10n.macAppFlowTargetMissing,
              'Selected node is missing from current profile',
            ),
          );
        } else {
          nextMap[app.id] = entry.copyWith(
            proxiedTcpCount: r.matchedTcpCount + r.matchedUdpCount,
            configEpoch: snap.configEpoch,
          );
        }
      }
      state = Map.unmodifiable(nextMap);
      _syncPollTimer();
    } catch (e) {
      commonPrint.log('[AppFlow] syncMacRules error: $e', logLevel: LogLevel.warning);
    }
  }

  Future<void> _reconcileMacRules(
    AppFlowBackend backend,
    List<AppFlowSessionState> runningSessions,
  ) async {
    AppFlowCoreRulesSnapshot snap;
    try {
      snap = await backend.getRules();
    } catch (_) {
      await handleCoreDisconnected();
      return;
    }

    if (!snap.coreActive) {
      await handleCoreDisconnected();
      return;
    }

    final bySession = <String, AppFlowCoreRuleStatus>{
      for (final r in snap.rules) r.sessionId: r,
    };
    final tunEnabled =
        ref.read(patchClashConfigProvider).tun.enable &&
        ref.read(realTunEnableProvider);

    // If Go core restarted and dropped rules while enabled apps exist, re-push!
    final missingInCore = runningSessions.any((s) => !bySession.containsKey(s.sessionId));
    if (missingInCore) {
      await syncMacRules();
      return;
    }

    if (!ref.mounted) return;
    final nextState = Map<String, AppFlowSessionState>.from(state);

    for (final current in runningSessions) {
      final coreRule = bySession[current.sessionId];
      if (coreRule == null || !coreRule.active) {
        final reason = coreRule?.invalidReason.isNotEmpty == true
            ? coreRule!.invalidReason
            : 'rule_lost';
        nextState[current.appId] = current.copyWith(
          status: AppFlowSessionStatus.failed,
          rootAlive: false,
          managedProcessCount: 0,
          errorStage: 'route',
          errorCode: reason,
          errorMessage: reason == 'target_missing'
              ? _safeMacL10n(
                  (l10n) => l10n.macAppFlowTargetMissing,
                  'Selected node is missing from current profile',
                )
              : _safeMacL10n(
                  (l10n) => l10n.macAppFlowRuleInactive,
                  'Rule is not active',
                ),
        );
        continue;
      }

      final total = coreRule.matchedTcpCount + coreRule.matchedUdpCount;
      nextState[current.appId] = current.copyWith(
        status: tunEnabled
            ? AppFlowSessionStatus.active
            : AppFlowSessionStatus.partial,
        rootAlive: true,
        managedProcessCount: 1,
        proxiedTcpCount: total,
        coverageNote: tunEnabled
            ? 'TCP ${coreRule.matchedTcpCount} · UDP ${coreRule.matchedUdpCount}'
            : 'System Proxy',
        configEpoch: snap.configEpoch,
      );
    }

    if (ref.mounted) {
      state = Map.unmodifiable(nextState);
      _syncPollTimer();
    }
  }

  String _safeMacL10n(
    String Function(AppLocalizations l10n) selector,
    String fallback,
  ) {
    try {
      return selector(currentAppLocalizations);
    } catch (_) {
      return fallback;
    }
  }
}

final appFlowSessionsProvider =
    NotifierProvider<AppFlowSessionsNotifier, Map<String, AppFlowSessionState>>(
      AppFlowSessionsNotifier.new,
    );
