import 'dart:typed_data';

import 'package:appflow/appflow.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/proxies/common.dart';

enum _MacAppListTab { managed, running }

enum _MacTargetTab { all, group, node, builtin }

/// macOS Liquid Glass AppFlow Studio built for Mihomo `utun` (VIF) dynamic
/// `.app` bundle & PPID child-process ancestry routing.
class MacAppFlowStudioView extends ConsumerStatefulWidget {
  const MacAppFlowStudioView({super.key});

  @override
  ConsumerState<MacAppFlowStudioView> createState() =>
      _MacAppFlowStudioViewState();
}

class _MacAppFlowStudioViewState extends ConsumerState<MacAppFlowStudioView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _targetSearchController = TextEditingController();
  _MacAppListTab _listTab = _MacAppListTab.managed;
  _MacTargetTab _targetTab = _MacTargetTab.all;
  bool _scopeExpanded = true;
  bool _batchTesting = false;
  List<AppFlowDiscoveredApp> _runningApps = const [];
  bool _loadingRunning = false;

  @override
  void dispose() {
    _searchController.dispose();
    _targetSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadRunningApps() async {
    if (_loadingRunning) return;
    setState(() => _loadingRunning = true);
    try {
      final list = await ref.read(appFlowBackendProvider).listRunningApps();
      if (mounted) {
        setState(() => _runningApps = list);
      }
    } finally {
      if (mounted) {
        setState(() => _loadingRunning = false);
      }
    }
  }

  Future<void> _runBatchDelayTest(List<AppFlowTargetOption> items) async {
    if (_batchTesting || items.isEmpty) return;
    setState(() => _batchTesting = true);
    try {
      final proxies = [
        for (final item in items)
          if (item.kind == AppFlowTargetKind.node)
            Proxy(name: item.name, type: item.subtitle),
      ];
      if (proxies.isNotEmpty) {
        await delayTest(proxies);
      }
    } finally {
      if (mounted) setState(() => _batchTesting = false);
    }
  }

  AppFlowApp? _resolveSelected(List<AppFlowApp> apps, String? selectedId) {
    if (apps.isEmpty) return null;
    if (selectedId != null) {
      for (final item in apps) {
        if (item.id == selectedId) return item;
      }
    }
    return apps.first;
  }

  String _extractBundlePath(String rawPath) {
    final lower = rawPath.toLowerCase();
    if (lower.endsWith('.app')) return rawPath;
    final idx = lower.indexOf('.app/');
    if (idx >= 0) return rawPath.substring(0, idx + 4);
    return rawPath;
  }

  Future<void> _selectTargetAndHotSwap(
    AppFlowApp app,
    AppFlowSessionState session,
    String targetName,
  ) async {
    ref
        .read(appFlowAppsProvider.notifier)
        .setTargetProxy(app.id, targetName);
    if (session.isLive) {
      // Hot-swap active macOS rule immediately (<1ms in Go core, zero drop).
      await ref.read(appFlowSessionsProvider.notifier).stopApp(app.id);
      await ref.read(appFlowSessionsProvider.notifier).startApp(app.id);
    }
  }

  Future<void> _openAddDialog() async {
    final picked = await showDialog<AppFlowDiscoveredApp>(
      context: context,
      builder: (_) => _MacAddAppDialog(backend: ref.read(appFlowBackendProvider)),
    );
    if (picked == null || !mounted) return;
    final created = ref
        .read(appFlowAppsProvider.notifier)
        .addOrSelect(name: picked.name, executablePath: picked.executablePath);
    ref.read(appFlowSelectedAppIdProvider.notifier).select(created.id);
    setState(() => _listTab = _MacAppListTab.managed);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final qx = context.quanX;
    final apps = ref.watch(appFlowAppsProvider);
    final selectedId = ref.watch(appFlowSelectedAppIdProvider);
    final selectedApp = _resolveSelected(apps, selectedId);
    final sessions = ref.watch(appFlowSessionsProvider);
    final targets = ref.watch(appFlowTargetsProvider);
    final tunEnabled = ref.watch(
      patchClashConfigProvider.select((s) => s.tun.enable),
    );
    final activeCount = sessions.values.where((s) => s.isRunning).length;

    final query = _searchController.text.trim().toLowerCase();
    final filteredManaged = apps.where((a) {
      if (query.isEmpty) return true;
      return a.name.toLowerCase().contains(query) ||
          a.executablePath.toLowerCase().contains(query);
    }).toList();
    final filteredRunning = _runningApps.where((a) {
      if (query.isEmpty) return true;
      return a.name.toLowerCase().contains(query) ||
          a.executablePath.toLowerCase().contains(query);
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top VIF Status Strip
          _buildVifBanner(
            context: context,
            tokens: tokens,
            tunEnabled: tunEnabled,
            managedCount: apps.length,
            activeCount: activeCount,
          ),
          const SizedBox(height: 12),
          // Master-Detail Glass Workspace
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 760;
                final leftPane = _buildLeftPane(
                  context: context,
                  tokens: tokens,
                  qx: qx,
                  managedApps: filteredManaged,
                  runningApps: filteredRunning,
                  selectedApp: selectedApp,
                  sessions: sessions,
                  totalManaged: apps.length,
                );
                final rightPane = _buildRightPane(
                  context: context,
                  tokens: tokens,
                  qx: qx,
                  app: selectedApp,
                  session: selectedApp == null
                      ? null
                      : (sessions[selectedApp.id] ??
                            AppFlowSessionState(appId: selectedApp.id)),
                  targets: targets,
                  tunEnabled: tunEnabled,
                );
                if (narrow) {
                  return Column(
                    children: [
                      SizedBox(height: 220, child: leftPane),
                      const SizedBox(height: 12),
                      Expanded(child: rightPane),
                    ],
                  );
                }
                return Row(
                  children: [
                    SizedBox(width: 300, child: leftPane),
                    const SizedBox(width: 12),
                    Expanded(child: rightPane),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVifBanner({
    required BuildContext context,
    required MacGlassTokens tokens,
    required bool tunEnabled,
    required int managedCount,
    required int activeCount,
  }) {
    final accent = tunEnabled
        ? const Color(0xFF34C759)
        : const Color(0xFFFF9500);
    return MacGlassSurface(
      radius: MacGlassRadii.panel,
      shadow: false,
      accentTint: accent,
      accentTintAlpha: tokens.isDark ? 0.14 : 0.08,
      borderColor: accent.withValues(alpha: 0.34),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent,
              boxShadow: [
                BoxShadow(color: accent.withValues(alpha: 0.55), blurRadius: 6),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tunEnabled
                  ? 'VIF 虚拟网卡已接管 · utun · 按 .app Bundle 与子进程树实时路由（已启用 $activeCount / $managedCount）'
                  : 'VIF 虚拟网卡未开启 · 规则可先配置并待命，开启后全协议接管 TCP / UDP / QUIC',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (!tunEnabled) ...[
            MacGlassPill(
              accentTint: const Color(0xFF34C759),
              onTap: () {
                ref
                    .read(patchClashConfigProvider.notifier)
                    .update((s) => s.copyWith.tun(enable: true));
              },
              child: Text(
                '开启 VIF',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF34C759),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          MacGlassPill(
            accentTint: tokens.accent,
            onTap: _openAddDialog,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(QuanXIcons.plus, size: 13, color: tokens.accent),
                const SizedBox(width: 4),
                Text(
                  '添加应用',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
              ],
            ),
          ),
          if (activeCount > 0) ...[
            const SizedBox(width: 8),
            MacGlassPill(
              onTap: () => ref.read(appFlowSessionsProvider.notifier).stopAll(),
              child: Text(
                '全部暂停',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.quanX.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLeftPane({
    required BuildContext context,
    required MacGlassTokens tokens,
    required QuanXColors qx,
    required List<AppFlowApp> managedApps,
    required List<AppFlowDiscoveredApp> runningApps,
    required AppFlowApp? selectedApp,
    required Map<String, AppFlowSessionState> sessions,
    required int totalManaged,
  }) {
    return MacGlassSurface(
      radius: MacGlassRadii.card,
      enableHoverSheen: false,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: tokens.sunkenWell,
                    borderRadius: BorderRadius.circular(MacGlassRadii.control),
                    border: Border.all(
                      color: tokens.hairlineBorder,
                      width: 0.75,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(QuanXIcons.search, size: 13.5, color: qx.textTertiary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          style: Theme.of(context).textTheme.bodySmall,
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: '搜索 .app 或进程…',
                            hintStyle: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: qx.textTertiary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MacGlassSegmentedControl<_MacAppListTab>(
            items: _MacAppListTab.values,
            selected: _listTab,
            height: 28,
            labelBuilder: (tab) =>
                tab == _MacAppListTab.managed ? '已托管 ($totalManaged)' : '运行中',
            onSelected: (tab) {
              setState(() => _listTab = tab);
              if (tab == _MacAppListTab.running) {
                _loadRunningApps();
              }
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _listTab == _MacAppListTab.managed
                ? _buildManagedList(
                    context: context,
                    tokens: tokens,
                    qx: qx,
                    apps: managedApps,
                    selectedApp: selectedApp,
                    sessions: sessions,
                  )
                : _buildRunningList(
                    context: context,
                    tokens: tokens,
                    qx: qx,
                    running: runningApps,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildManagedList({
    required BuildContext context,
    required MacGlassTokens tokens,
    required QuanXColors qx,
    required List<AppFlowApp> apps,
    required AppFlowApp? selectedApp,
    required Map<String, AppFlowSessionState> sessions,
  }) {
    if (apps.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(QuanXIcons.split, size: 28, color: qx.textTertiary),
            const SizedBox(height: 8),
            Text(
              '尚未添加 macOS 应用',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: qx.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            MacGlassPill(
              accentTint: tokens.accent,
              onTap: _openAddDialog,
              child: Text(
                '+ 从 /Applications 添加',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: tokens.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: apps.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final app = apps[index];
        final session = sessions[app.id] ?? AppFlowSessionState(appId: app.id);
        final selected = selectedApp?.id == app.id;
        final isLive = session.isRunning;
        final routeLabel = app.targetProxy?.isNotEmpty == true
            ? app.targetProxy!
            : '未绑定出口';

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
              ref.read(appFlowSelectedAppIdProvider.notifier).select(app.id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(MacGlassRadii.panel),
                color: selected
                    ? tokens.accent.withValues(alpha: tokens.isDark ? 0.22 : 0.12)
                    : tokens.sunkenWell.withValues(alpha: 0.65),
                border: Border.all(
                  color: selected
                      ? tokens.accent.withValues(alpha: 0.55)
                      : tokens.hairlineBorder,
                  width: selected ? 1.0 : 0.75,
                ),
              ),
              child: Row(
                children: [
                  _MacAppIcon(executablePath: app.executablePath, name: app.name, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isLive
                                    ? const Color(0xFF34C759)
                                    : qx.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                routeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: macMonoStyle(
                                  Theme.of(context).textTheme.labelSmall,
                                  fontSize: 10.5,
                                  color: isLive
                                      ? tokens.accent
                                      : qx.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (isLive && session.proxiedTcpCount > 0)
                    Text(
                      '${session.proxiedTcpCount} 连接',
                      style: macMonoStyle(
                        Theme.of(context).textTheme.labelSmall,
                        fontSize: 10,
                        color: qx.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRunningList({
    required BuildContext context,
    required MacGlassTokens tokens,
    required QuanXColors qx,
    required List<AppFlowDiscoveredApp> running,
  }) {
    if (_loadingRunning) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (running.isEmpty) {
      return Center(
        child: Text(
          '未检测到其他运行中的应用',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: qx.textTertiary,
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: running.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final item = running[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MacGlassRadii.panel),
            color: tokens.sunkenWell.withValues(alpha: 0.65),
            border: Border.all(color: tokens.hairlineBorder, width: 0.75),
          ),
          child: Row(
            children: [
              _MacAppIcon(
                executablePath: item.executablePath,
                name: item.name,
                size: 30,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (item.publisher.isNotEmpty)
                      Text(
                        item.publisher,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: macMonoStyle(
                          Theme.of(context).textTheme.labelSmall,
                          fontSize: 10,
                          color: qx.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              MacGlassPill(
                accentTint: tokens.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                onTap: () {
                  final created = ref
                      .read(appFlowAppsProvider.notifier)
                      .addOrSelect(
                        name: item.name,
                        executablePath: item.executablePath,
                      );
                  ref.read(appFlowSelectedAppIdProvider.notifier).select(created.id);
                  setState(() => _listTab = _MacAppListTab.managed);
                },
                child: Text(
                  '+ 托管',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRightPane({
    required BuildContext context,
    required MacGlassTokens tokens,
    required QuanXColors qx,
    required AppFlowApp? app,
    required AppFlowSessionState? session,
    required List<AppFlowTargetOption> targets,
    required bool tunEnabled,
  }) {
    if (app == null || session == null) {
      return MacGlassSurface(
        radius: MacGlassRadii.card,
        child: Center(
          child: Text(
            '请从左侧选择一个 macOS 应用以绑定独立出口策略',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: qx.textSecondary,
            ),
          ),
        ),
      );
    }

    final bundlePath = _extractBundlePath(app.executablePath);
    final isLive = session.isRunning;
    final targetQuery = _targetSearchController.text.trim().toLowerCase();
    final filteredTargets = targets.where((t) {
      final matchesTab = switch (_targetTab) {
        _MacTargetTab.all => true,
        _MacTargetTab.group => t.kind == AppFlowTargetKind.group,
        _MacTargetTab.node => t.kind == AppFlowTargetKind.node,
        _MacTargetTab.builtin =>
          t.kind == AppFlowTargetKind.direct || t.kind == AppFlowTargetKind.reject,
      };
      if (!matchesTab) return false;
      if (targetQuery.isEmpty) return true;
      return t.name.toLowerCase().contains(targetQuery) ||
          t.subtitle.toLowerCase().contains(targetQuery);
    }).toList();

    return MacGlassSurface(
      radius: MacGlassRadii.card,
      enableHoverSheen: false,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // App Header
          Row(
            children: [
              _MacAppIcon(
                executablePath: app.executablePath,
                name: app.name,
                size: 50,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MacGlassPill(
                          accentTint: isLive
                              ? (tunEnabled
                                    ? const Color(0xFF34C759)
                                    : const Color(0xFFFF9500))
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(
                            isLive
                                ? (tunEnabled ? '● 路由生效中' : '● 规则待命')
                                : '未启用',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: isLive
                                      ? (tunEnabled
                                            ? const Color(0xFF34C759)
                                            : const Color(0xFFFF9500))
                                      : qx.textSecondary,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: bundlePath));
                        globalState.showNotifier(
                          context.appLocalizations.appFlowPathCopied,
                        );
                      },
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Text(
                          bundlePath,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: macMonoStyle(
                            Theme.of(context).textTheme.labelSmall,
                            fontSize: 11,
                            color: qx.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              MacGlassToggle(
                value: isLive,
                activeColor: const Color(0xFF34C759),
                onChanged: (next) async {
                  if (next) {
                    await ref
                        .read(appFlowSessionsProvider.notifier)
                        .startApp(app.id);
                  } else {
                    await ref
                        .read(appFlowSessionsProvider.notifier)
                        .stopApp(app.id);
                  }
                },
              ),
              const SizedBox(width: 10),
              MacGlassPill(
                onTap: () {
                  ref.read(appFlowSessionsProvider.notifier).launchApp(app.id);
                },
                child: Text(
                  '打开应用',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: '移除托管',
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () async {
                      if (isLive) {
                        await ref
                            .read(appFlowSessionsProvider.notifier)
                            .stopApp(app.id);
                      }
                      ref.read(appFlowAppsProvider.notifier).removeApp(app.id);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        QuanXIcons.trash2,
                        size: 15,
                        color: qx.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (session.errorMessage.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: qx.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: qx.danger.withValues(alpha: 0.30)),
              ),
              child: Text(
                session.errorMessage,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: qx.danger,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          // Egress Binding Header & Filter
          Row(
            children: [
              Text(
                '出站策略绑定',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 240,
                child: MacGlassSegmentedControl<_MacTargetTab>(
                  items: _MacTargetTab.values,
                  selected: _targetTab,
                  height: 28,
                  labelBuilder: (tab) => switch (tab) {
                    _MacTargetTab.all => '全部',
                    _MacTargetTab.group => '代理组',
                    _MacTargetTab.node => '节点',
                    _MacTargetTab.builtin => '直连/拒绝',
                  },
                  onSelected: (tab) => setState(() => _targetTab = tab),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 150,
                height: 28,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: tokens.sunkenWell,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.hairlineBorder, width: 0.75),
                  ),
                  child: TextField(
                    controller: _targetSearchController,
                    onChanged: (_) => setState(() {}),
                    style: Theme.of(context).textTheme.bodySmall,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '筛选出口…',
                      hintStyle: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: qx.textTertiary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              MacGlassPill(
                onTap: _batchTesting
                    ? null
                    : () => _runBatchDelayTest(filteredTargets),
                child: Text(
                  _batchTesting ? '测速中…' : '⚡ 批量测速',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 2-Column Glass Egress Grid
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisExtent: 50,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: filteredTargets.length,
              itemBuilder: (context, index) {
                final option = filteredTargets[index];
                final isSelected = app.targetProxy == option.name;
                final delay = option.delay;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () =>
                        _selectTargetAndHotSwap(app, session, option.name),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 130),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(MacGlassRadii.nav),
                        color: isSelected
                            ? tokens.accent.withValues(
                                alpha: tokens.isDark ? 0.25 : 0.13,
                              )
                            : tokens.sunkenWell.withValues(alpha: 0.70),
                        border: Border.all(
                          color: isSelected
                              ? tokens.accent.withValues(alpha: 0.72)
                              : tokens.hairlineBorder,
                          width: isSelected ? 1.1 : 0.75,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? tokens.accent
                                  : (option.kind == AppFlowTargetKind.direct
                                        ? const Color(0xFF34C759)
                                        : option.kind ==
                                              AppFlowTargetKind.reject
                                        ? qx.danger
                                        : qx.textTertiary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  option.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                ),
                                Text(
                                  option.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        fontSize: 10,
                                        color: qx.textTertiary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (delay != null && delay > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${delay}ms',
                              style: macMonoStyle(
                                Theme.of(context).textTheme.labelSmall,
                                fontSize: 10.5,
                                color: delay < 120
                                    ? const Color(0xFF34C759)
                                    : const Color(0xFFFF9500),
                              ),
                            ),
                          ],
                          if (isSelected) ...[
                            const SizedBox(width: 5),
                            Icon(
                              QuanXIcons.check,
                              size: 13.5,
                              color: tokens.accent,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Collapsible Bundle & Process-Tree Scope Inspector
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.sunkenWell,
              borderRadius: BorderRadius.circular(MacGlassRadii.panel),
              border: Border.all(color: tokens.hairlineBorder, width: 0.75),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _scopeExpanded = !_scopeExpanded),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Row(
                      children: [
                        Icon(
                          _scopeExpanded
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_right,
                          size: 16,
                          color: qx.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Bundle 与子进程树覆盖范围（自动继承）',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: qx.textSecondary,
                              ),
                        ),
                        const Spacer(),
                        if (session.coverageNote.isNotEmpty)
                          Flexible(
                            child: Text(
                              session.coverageNote,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: macMonoStyle(
                                Theme.of(context).textTheme.labelSmall,
                                fontSize: 10.5,
                                color: qx.textTertiary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_scopeExpanded) ...[
                  const SizedBox(height: 6),
                  Text(
                    '├─ Bundle 前缀  $bundlePath/\n'
                    '├─ 内置 Helper  Contents/Frameworks/*Helper* (Renderer / GPU / Plugin)\n'
                    '└─ 子进程继承   PPID 祖先链向上追踪 8 层 (git / curl / node / ssh)',
                    style: macMonoStyle(
                      Theme.of(context).textTheme.labelSmall,
                      fontSize: 10.5,
                      color: qx.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacAppIcon extends ConsumerWidget {
  const _MacAppIcon({
    required this.executablePath,
    required this.name,
    required this.size,
  });

  final String executablePath;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iconAsync = ref.watch(appFlowExecutableIconProvider(executablePath));
    final bytes = iconAsync.asData?.value;
    if (bytes != null && bytes.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.memory(
          Uint8List.fromList(bytes),
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    final letter = name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        color: Color(AppFlowApp.defaultColorForName(name)).withValues(alpha: 0.22),
      ),
      child: Center(
        child: Text(
          letter,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _MacAddAppDialog extends StatefulWidget {
  const _MacAddAppDialog({required this.backend});

  final AppFlowBackend backend;

  @override
  State<_MacAddAppDialog> createState() => _MacAddAppDialogState();
}

class _MacAddAppDialogState extends State<_MacAddAppDialog> {
  final TextEditingController _search = TextEditingController();
  List<AppFlowDiscoveredApp> _apps = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await widget.backend.discoverInstalledApps();
    if (mounted) {
      setState(() {
        _apps = list;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickManual() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: '选择 macOS 应用或可执行文件',
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty || !mounted) return;
    final inspected = await widget.backend.inspectExecutable(path);
    if (!mounted) return;
    if (!inspected.exists) {
      globalState.showNotifier('未找到可执行文件：$path');
      return;
    }
    Navigator.of(context).pop(
      AppFlowDiscoveredApp(
        name: inspected.displayName.isNotEmpty ? inspected.displayName : path,
        executablePath: inspected.canonicalPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final q = _search.text.trim().toLowerCase();
    final filtered = _apps.where((a) {
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) ||
          a.publisher.toLowerCase().contains(q) ||
          a.executablePath.toLowerCase().contains(q);
    }).toList();

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: SizedBox(
        width: 480,
        height: 460,
        child: MacGlassSurface(
          radius: MacGlassRadii.popover,
          blur: true,
          blurSigma: 26,
          enableHoverSheen: false,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '添加 macOS 应用',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  MacGlassPill(
                    onTap: _pickManual,
                    child: Text(
                      '手动浏览…',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: tokens.sunkenWell,
                  borderRadius: BorderRadius.circular(MacGlassRadii.control),
                  border: Border.all(color: tokens.hairlineBorder, width: 0.75),
                ),
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: Theme.of(context).textTheme.bodySmall,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: '搜索 /Applications 已安装应用…',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (context, index) {
                          final app = filtered[index];
                          return MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(app),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    MacGlassRadii.nav,
                                  ),
                                  color: tokens.sunkenWell.withValues(alpha: 0.5),
                                ),
                                child: Row(
                                  children: [
                                    _MacAppIcon(
                                      executablePath: app.executablePath,
                                      name: app.name,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            app.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                          if (app.publisher.isNotEmpty)
                                            Text(
                                              app.publisher,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: macMonoStyle(
                                                Theme.of(context)
                                                    .textTheme
                                                    .labelSmall,
                                                fontSize: 10,
                                                color: context.quanX.textTertiary,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
