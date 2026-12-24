import 'package:appflow/appflow.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/proxies/common.dart';
import 'package:quanclash/widgets/dialog.dart';
import 'package:quanclash/widgets/text.dart';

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
    await ref
        .read(appFlowSessionsProvider.notifier)
        .activateMacApp(app.id, targetProxy: targetName, ensureVif: true);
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

  Future<void> _confirmStopAll(int activeCount) async {
    final l10n = context.appLocalizations;
    final qx = context.quanX;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => CommonDialog(
        title: l10n.appFlowStopAll,
        backgroundColor: qx.surface,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: qx.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
        child: Text(
          l10n.macAppFlowStopAllConfirmBody('$activeCount'),
          style: TextStyle(color: qx.textSecondary),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(appFlowSessionsProvider.notifier).stopAll();
    }
  }

  Future<void> _confirmRemoveApp(AppFlowApp app, bool isLive) async {
    final l10n = context.appLocalizations;
    final qx = context.quanX;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => CommonDialog(
        title: l10n.macAppFlowRemoveManaged,
        backgroundColor: qx.surface,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: qx.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.delete),
          ),
        ],
        child: Text(
          l10n.macAppFlowRemoveConfirmBody(app.name),
          style: TextStyle(color: qx.textSecondary),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    if (isLive) {
      await ref.read(appFlowSessionsProvider.notifier).stopApp(app.id);
    }
    if (mounted) {
      ref.read(appFlowAppsProvider.notifier).removeApp(app.id);
    }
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
    return Row(
      children: [
        Tooltip(
          message: context.appLocalizations.macAppFlowToggleVifTip,
          child: MacGlassPill(
            accentTint: accent,
            onTap: () {
              ref
                  .read(patchClashConfigProvider.notifier)
                  .update((s) => s.copyWith.tun(enable: !tunEnabled));
            },
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.55),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  tunEnabled
                      ? context.appLocalizations.macAppFlowVifActive
                      : context.appLocalizations.macAppFlowEnableVif,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 13,
                  color: accent.withValues(alpha: 0.8),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          context.appLocalizations.macAppFlowActiveCount(
            '$activeCount',
            '$managedCount',
          ),
          style: macMonoStyle(
            Theme.of(context).textTheme.labelSmall,
            fontSize: 11.5,
            color: context.quanX.textSecondary,
          ),
        ),
        const Spacer(),
        if (activeCount > 0) ...[
          MacGlassPill(
            onTap: () => _confirmStopAll(activeCount),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              context.appLocalizations.appFlowStopAll,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 12,
                color: context.quanX.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        MacGlassPill(
          accentTint: tokens.accent,
          onTap: _openAddDialog,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MacIcon(
                MacSFSymbols.plus,
                fallback: QuanXIcons.plus,
                size: 13,
                color: tokens.accent,
              ),
              const SizedBox(width: 5),
              Text(
                context.appLocalizations.appFlowAddApp,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.accent,
                ),
              ),
            ],
          ),
        ),
      ],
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
    return MacContentSurface(
      radius: MacGlassRadii.card,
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
                      MacIcon(
                        MacSFSymbols.search,
                        fallback: QuanXIcons.search,
                        size: 13,
                        color: qx.textTertiary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          style: Theme.of(context).textTheme.bodySmall,
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: context.appLocalizations.macAppFlowSearchHint,
                            hintStyle: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: qx.textTertiary),
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            child: MacIcon(
                              MacSFSymbols.close,
                              fallback: QuanXIcons.x,
                              size: 12,
                              color: qx.textTertiary,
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
          Row(
            children: [
              Expanded(
                child: MacGlassSegmentedControl<_MacAppListTab>(
                  items: _MacAppListTab.values,
                  selected: _listTab,
                  height: 28,
                  labelBuilder: (tab) => tab == _MacAppListTab.managed
                      ? context.appLocalizations.macAppFlowManagedCount(
                          '$totalManaged',
                        )
                      : context.appLocalizations.appFlowStatusActive,
                  onSelected: (tab) {
                    setState(() => _listTab = tab);
                    if (tab == _MacAppListTab.running) {
                      _loadRunningApps();
                    }
                  },
                ),
              ),
              if (_listTab == _MacAppListTab.running) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: context.appLocalizations.macAppFlowRefreshRunning,
                  child: MacGlassPill(
                    padding: const EdgeInsets.all(6),
                    onTap: _loadingRunning ? null : _loadRunningApps,
                    child: MacIcon(
                      MacSFSymbols.refresh,
                      fallback: QuanXIcons.refreshCw,
                      size: 13,
                      color: qx.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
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
              context.appLocalizations.macAppFlowEmptyTitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: qx.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            MacGlassPill(
              accentTint: tokens.accent,
              onTap: _openAddDialog,
              child: Text(
                context.appLocalizations.macAppFlowAddFromApps,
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
            : context.appLocalizations.appFlowUnsetEgress;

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
                              child: EmojiText(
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
                      context.appLocalizations.macAppFlowConnectionsCount(
                        '${session.proxiedTcpCount}',
                      ),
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
          context.appLocalizations.macAppFlowNoRunningApps,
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
                  context.appLocalizations.macAppFlowManageAction,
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
      return MacContentSurface(
        radius: MacGlassRadii.card,
        child: Center(
          child: Text(
            context.appLocalizations.macAppFlowSelectAppHint,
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

    return MacContentSurface(
      radius: MacGlassRadii.card,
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
                                ? (session.proxiedTcpCount > 0
                                      ? '● ${context.appLocalizations.macAppFlowRuleActive} · ${session.proxiedTcpCount}'
                                      : (tunEnabled
                                            ? '● ${context.appLocalizations.macAppFlowRuleActive}'
                                            : '● ${context.appLocalizations.macAppFlowRuleSystemProxyOnly}'))
                                : context.appLocalizations.macAppFlowRuleDisabled,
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
                    Tooltip(
                      message: context.appLocalizations.macAppFlowCopyPathTip,
                      child: GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: bundlePath));
                          globalState.showNotifier(
                            context.appLocalizations.appFlowPathCopied,
                          );
                        },
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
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
                              const SizedBox(width: 5),
                              MacIcon(
                                MacSFSymbols.copy,
                                fallback: QuanXIcons.copy,
                                size: 11,
                                color: qx.textTertiary,
                              ),
                            ],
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
                        .activateMacApp(app.id, ensureVif: true);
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
                  context.appLocalizations.macAppFlowOpenApp,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: context.appLocalizations.macAppFlowRemoveManaged,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _confirmRemoveApp(app, isLive),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: MacIcon(
                        MacSFSymbols.trash,
                        fallback: QuanXIcons.trash2,
                        size: 14.5,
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
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.appLocalizations.macAppFlowEgressBinding,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(
                width: 240,
                child: MacGlassSegmentedControl<_MacTargetTab>(
                  items: _MacTargetTab.values,
                  selected: _targetTab,
                  height: 28,
                  labelBuilder: (tab) => switch (tab) {
                    _MacTargetTab.all => context.appLocalizations.appFlowFilterAll,
                    _MacTargetTab.group =>
                      context.appLocalizations.appFlowFilterGroups,
                    _MacTargetTab.node =>
                      context.appLocalizations.appFlowFilterNodes,
                    _MacTargetTab.builtin =>
                      context.appLocalizations.macAppFlowFilterBuiltin,
                  },
                  onSelected: (tab) => setState(() => _targetTab = tab),
                ),
              ),
              SizedBox(
                width: 160,
                height: 28,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: tokens.sunkenWell,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.hairlineBorder, width: 0.75),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _targetSearchController,
                          onChanged: (_) => setState(() {}),
                          style: Theme.of(context).textTheme.bodySmall,
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: context
                                .appLocalizations
                                .macAppFlowFilterEgressHint,
                            hintStyle: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: qx.textTertiary),
                          ),
                        ),
                      ),
                      if (_targetSearchController.text.isNotEmpty)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              _targetSearchController.clear();
                              setState(() {});
                            },
                            child: MacIcon(
                              MacSFSymbols.close,
                              fallback: QuanXIcons.x,
                              size: 11.5,
                              color: qx.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              MacGlassPill(
                onTap: _batchTesting
                    ? null
                    : () => _runBatchDelayTest(filteredTargets),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_batchTesting) ...[
                      MacIcon(
                        MacSFSymbols.delayTest,
                        fallback: QuanXIcons.zap,
                        size: 12,
                        color: tokens.accent,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      _batchTesting
                          ? context.appLocalizations.macTestingDelay
                          : context.appLocalizations.macBatchDelayTest,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: tokens.accent,
                      ),
                    ),
                  ],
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
                                EmojiText(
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
                          if (option.kind == AppFlowTargetKind.node) ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: context.appLocalizations.delayTest,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  proxyDelayTest(
                                    Proxy(
                                      name: option.name,
                                      type: option.subtitle,
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 3,
                                  ),
                                  child: delay != null && delay > 0
                                      ? Text(
                                          '${delay}ms',
                                          style: macMonoStyle(
                                            Theme.of(
                                              context,
                                            ).textTheme.labelSmall,
                                            fontSize: 10.5,
                                            color: delay < 120
                                                ? const Color(0xFF34C759)
                                                : const Color(0xFFFF9500),
                                          ),
                                        )
                                      : MacIcon(
                                          MacSFSymbols.delayTest,
                                          fallback: QuanXIcons.zap,
                                          size: 12,
                                          color: qx.textTertiary,
                                        ),
                                ),
                              ),
                            ),
                          ] else if (delay != null && delay > 0) ...[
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
                            MacIcon(
                              MacSFSymbols.check,
                              fallback: QuanXIcons.check,
                              size: 13,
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
    final l10n = context.appLocalizations;
    final picked = await FilePicker.pickFile(
      dialogTitle: l10n.macAppFlowChooseDialogTitle,
    );
    final path = picked?.path;
    if (path == null || path.isEmpty || !mounted) return;
    final inspected = await widget.backend.inspectExecutable(path);
    if (!mounted) return;
    if (!inspected.exists) {
      globalState.showNotifier(l10n.macAppFlowExecutableNotFound(path));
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
          blurSigma: 24,
          overlay: true,
          enableHoverSheen: false,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    context.appLocalizations.macAppFlowAddMacAppTitle,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  MacGlassPill(
                    onTap: _pickManual,
                    child: Text(
                      context.appLocalizations.macAppFlowBrowseManual,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    child: MacGlassPill(
                      padding: const EdgeInsets.all(6),
                      onTap: () => Navigator.of(context).pop(),
                      child: MacIcon(
                        MacSFSymbols.close,
                        fallback: QuanXIcons.x,
                        size: 13,
                        color: context.quanX.textSecondary,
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
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        style: Theme.of(context).textTheme.bodySmall,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: context
                              .appLocalizations
                              .macAppFlowSearchInstalledHint,
                        ),
                      ),
                    ),
                    if (_search.text.isNotEmpty)
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            _search.clear();
                            setState(() {});
                          },
                          child: MacIcon(
                            MacSFSymbols.close,
                            fallback: QuanXIcons.x,
                            size: 12,
                            color: context.quanX.textTertiary,
                          ),
                        ),
                      ),
                  ],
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
