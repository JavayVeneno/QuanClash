import 'package:appflow/appflow.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/l10n/l10n.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/proxies/card.dart';
import 'package:quanclash/views/proxies/common.dart';
import 'package:quanclash/widgets/widgets.dart';

enum _EgressFilter { all, group, node }

class AppFlowView extends ConsumerStatefulWidget {
  const AppFlowView({super.key});

  @override
  ConsumerState<AppFlowView> createState() => _AppFlowViewState();
}

class _AppFlowViewState extends ConsumerState<AppFlowView> {
  final TextEditingController _appSearchController = TextEditingController();
  final TextEditingController _egressSearchController = TextEditingController();
  String _appQuery = '';
  String _egressQuery = '';
  _EgressFilter _egressFilter = _EgressFilter.all;
  bool _scopeExpanded = false;
  bool _batchTestingDelays = false;

  Future<void> _runBatchDelayTest(List<AppFlowTargetOption> items) async {
    if (_batchTestingDelays || items.isEmpty) return;
    setState(() => _batchTestingDelays = true);
    try {
      final proxies = [
        for (final item in items) Proxy(name: item.name, type: item.subtitle),
      ];
      await delayTest(proxies);
    } finally {
      if (mounted) {
        setState(() => _batchTestingDelays = false);
      }
    }
  }

  @override
  void dispose() {
    _appSearchController.dispose();
    _egressSearchController.dispose();
    super.dispose();
  }

  AppFlowApp? _resolveSelectedApp(List<AppFlowApp> apps, String? selectedId) {
    if (apps.isEmpty) return null;
    if (selectedId != null) {
      for (final app in apps) {
        if (app.id == selectedId) return app;
      }
    }
    return apps.first;
  }

  Future<void> _openAddAppDialog() async {
    final added = await globalState.showCommonDialog<AppFlowApp>(
      context: context,
      child: _AddAppFlowDialog(
        backend: ref.read(appFlowBackendProvider),
      ),
    );
    if (added == null || !mounted) return;
    final entry = ref
        .read(appFlowAppsProvider.notifier)
        .addOrSelect(
          name: added.name,
          executablePath: added.executablePath,
        );
    ref.read(appFlowSelectedAppIdProvider.notifier).select(entry.id);
  }

  Future<void> _confirmAndStopApp(AppFlowApp app) async {
    final l10n = context.appLocalizations;
    final confirmed = await globalState.showCommonDialog<bool>(
      context: context,
      child: _StopConfirmDialog(
        title: l10n.appFlowStopConfirmTitle,
        body: l10n.appFlowStopConfirmBody(app.name),
        note: l10n.appFlowStopConfirmNote,
        confirmLabel: l10n.appFlowStopConfirmAction,
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(appFlowSessionsProvider.notifier).stopApp(app.id);
    }
  }

  Future<void> _confirmAndStopAll(int runningCount) async {
    final l10n = context.appLocalizations;
    final confirmed = await globalState.showCommonDialog<bool>(
      context: context,
      child: _StopConfirmDialog(
        title: l10n.appFlowStopConfirmTitle,
        body: l10n.appFlowStopAllConfirmBody(runningCount),
        note: l10n.appFlowStopConfirmNote,
        confirmLabel: l10n.appFlowStopConfirmAction,
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(appFlowSessionsProvider.notifier).stopAll();
    }
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    globalState.showNotifier(context.appLocalizations.appFlowPathCopied);
  }

  void _openAppLogs(String appName) {
    ref.read(logFilterProvider.notifier).focusAppFlowApp(appName);
    if (!ref.read(appSettingProvider).openLogs) {
      ref
          .read(appSettingProvider.notifier)
          .update((state) => state.copyWith(openLogs: true));
    }
    ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.logs);
  }

  Future<void> _openCoverageDetailsDialog(AppFlowApp app) async {
    await globalState.showCommonDialog<void>(
      context: context,
      child: _AppFlowCoverageDetailsDialog(
        app: app,
        onOpenAppLogs: () => _openAppLogs(app.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qx = context.quanX;
    final l10n = context.appLocalizations;

    final apps = ref.watch(appFlowAppsProvider);
    final selectedId = ref.watch(appFlowSelectedAppIdProvider);
    final selectedApp = _resolveSelectedApp(apps, selectedId);
    final sessions = ref.watch(appFlowSessionsProvider);
    final targets = ref.watch(appFlowTargetsProvider);

    final systemProxyOn = ref.watch(
      proxyStateProvider.select((s) => s.isStart && s.systemProxy),
    );
    final tunOn = ref.watch(realTunEnableProvider);
    final coreConnected = ref.watch(
      coreStatusProvider.select((s) => s == CoreStatus.connected),
    );
    final coreInit = ref.watch(initProvider);
    final mihomoRunning = coreConnected && coreInit;

    final runningCount = sessions.values.where((s) => s.isRunning).length;

    final selectedSession = selectedApp != null
        ? (sessions[selectedApp.id] ?? AppFlowSessionState(appId: selectedApp.id))
        : null;

    return Container(
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 860;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1140),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(
                      context: context,
                      l10n: l10n,
                      qx: qx,
                      systemProxyOn: systemProxyOn,
                      tunOn: tunOn,
                      mihomoRunning: mihomoRunning,
                      runningCount: runningCount,
                    ),
                    const SizedBox(height: 12),
                    _buildFlowHeroCard(
                      context: context,
                      l10n: l10n,
                      qx: qx,
                      selectedApp: selectedApp,
                      session: selectedSession,
                      targets: targets,
                      mihomoRunning: mihomoRunning,
                    ),
                    const SizedBox(height: 12),
                    if (isWide)
                      SizedBox(
                        height: 416,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _buildAppsCard(
                                context: context,
                                l10n: l10n,
                                qx: qx,
                                apps: apps,
                                selectedApp: selectedApp,
                                sessions: sessions,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildEgressCard(
                                context: context,
                                l10n: l10n,
                                qx: qx,
                                selectedApp: selectedApp,
                                session: selectedSession,
                                targets: targets,
                                mihomoRunning: mihomoRunning,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      SizedBox(
                        height: 340,
                        child: _buildAppsCard(
                          context: context,
                          l10n: l10n,
                          qx: qx,
                          apps: apps,
                          selectedApp: selectedApp,
                          sessions: sessions,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 340,
                        child: _buildEgressCard(
                          context: context,
                          l10n: l10n,
                          qx: qx,
                          selectedApp: selectedApp,
                          session: selectedSession,
                          targets: targets,
                          mihomoRunning: mihomoRunning,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _buildScopeDisclosure(
                      context: context,
                      l10n: l10n,
                      qx: qx,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required AppLocalizations l10n,
    required QuanXColors qx,
    required bool systemProxyOn,
    required bool tunOn,
    required bool mihomoRunning,
    required int runningCount,
  }) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.appFlow,
              style: context.textTheme.headlineSmall?.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: qx.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              l10n.appFlowSubtitle,
              style: context.textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: qx.textSecondary,
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (runningCount > 0) ...[
              _StatusChip(
                label: l10n.appFlowRunningCount(runningCount),
                dotColor: qx.success,
                textColor: qx.success,
              ),
              OutlinedButton.icon(
                onPressed: () => _confirmAndStopAll(runningCount),
                style: OutlinedButton.styleFrom(
                  foregroundColor: qx.danger,
                  side: BorderSide(color: qx.danger.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                ),
                icon: const Icon(QuanXIcons.square, size: 11),
                label: Text(
                  l10n.appFlowStopAll,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            _StatusChip(
              label: systemProxyOn
                  ? l10n.appFlowSysProxyOn
                  : l10n.appFlowSysProxyOff,
              dotColor: systemProxyOn ? qx.info : qx.textTertiary,
              textColor: systemProxyOn ? qx.textPrimary : qx.textTertiary,
            ),
            _StatusChip(
              label: tunOn ? l10n.appFlowTunOn : l10n.appFlowTunOff,
              dotColor: tunOn ? qx.info : qx.textTertiary,
              textColor: tunOn ? qx.textPrimary : qx.textTertiary,
            ),
            _StatusChip(
              label: mihomoRunning
                  ? l10n.appFlowCoreRunning
                  : l10n.appFlowCoreStopped,
              dotColor: mihomoRunning ? qx.success : qx.danger,
              textColor: mihomoRunning ? qx.textPrimary : qx.danger,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFlowHeroCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required QuanXColors qx,
    required AppFlowApp? selectedApp,
    required AppFlowSessionState? session,
    required List<AppFlowTargetOption> targets,
    required bool mihomoRunning,
  }) {
    final isDark = context.isQuanXDark;
    final status = session?.status ?? AppFlowSessionStatus.stopped;

    final Color borderColor = switch (status) {
      AppFlowSessionStatus.active => qx.success.withValues(alpha: 0.30),
      AppFlowSessionStatus.partial => qx.warning.withValues(alpha: 0.34),
      AppFlowSessionStatus.failed => qx.danger.withValues(alpha: 0.30),
      _ => qx.accent.withValues(alpha: isDark ? 0.30 : 0.20),
    };

    final Gradient bgGradient = switch (status) {
      AppFlowSessionStatus.active => LinearGradient(
        colors: isDark
            ? [
                qx.success.withValues(alpha: 0.14),
                qx.accent.withValues(alpha: 0.08),
              ]
            : [const Color(0xFFEEFBF3), const Color(0xFFF3F0FF)],
      ),
      AppFlowSessionStatus.partial => LinearGradient(
        colors: isDark
            ? [
                qx.warning.withValues(alpha: 0.16),
                qx.warning.withValues(alpha: 0.05),
              ]
            : [const Color(0xFFFFF8E6), const Color(0xFFFFF2D6)],
      ),
      AppFlowSessionStatus.failed => LinearGradient(
        colors: isDark
            ? [
                qx.danger.withValues(alpha: 0.16),
                qx.danger.withValues(alpha: 0.05),
              ]
            : [const Color(0xFFFEF0F1), const Color(0xFFFDE8EA)],
      ),
      _ => LinearGradient(
        colors: isDark
            ? [
                qx.accent.withValues(alpha: 0.22),
                qx.accent.withValues(alpha: 0.10),
              ]
            : [const Color(0xFFF0ECFF), const Color(0xFFEBE5FF)],
      ),
    };

    final nodeBg = isDark
        ? qx.surface.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.82);
    final nodeBorder = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.white.withValues(alpha: 0.92);

    if (selectedApp == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          gradient: bgGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(QuanXIcons.split, color: qx.accent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.appFlowNoAppsHint,
                style: TextStyle(
                  fontSize: 12.5,
                  color: qx.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _openAddAppDialog,
              style: FilledButton.styleFrom(
                backgroundColor: qx.accent,
                foregroundColor: qx.onAccent,
              ),
              icon: const Icon(QuanXIcons.plus, size: 15),
              label: Text(l10n.appFlowAddApp),
            ),
          ],
        ),
      );
    }

    final displayTargetName = (session != null && session.isLive)
        ? (session.activeTargetProxy ?? selectedApp.targetProxy)
        : selectedApp.targetProxy;
    final displayTarget = displayTargetName != null
        ? _findTarget(targets, displayTargetName)
        : null;
    final pendingNextTarget =
        session != null &&
        session.isRunning &&
        selectedApp.targetProxy != null &&
        selectedApp.targetProxy != session.activeTargetProxy;

    final bridgeColor = _statusColor(status, qx);
    final bridgeLabel = switch (status) {
      AppFlowSessionStatus.stopped => l10n.appFlowBridgeStopped,
      AppFlowSessionStatus.starting => l10n.appFlowBridgeStarting,
      AppFlowSessionStatus.active => l10n.appFlowBridgeActive,
      AppFlowSessionStatus.partial => l10n.appFlowBridgePartial,
      AppFlowSessionStatus.stopping => l10n.appFlowBridgeStopping,
      AppFlowSessionStatus.failed => l10n.appFlowBridgeFailed,
    };

    final statusMessage = switch (status) {
      AppFlowSessionStatus.stopped =>
        displayTargetName == null
            ? l10n.appFlowMsgSelectEgress(selectedApp.name)
            : l10n.appFlowMsgReady,
      AppFlowSessionStatus.starting => l10n.appFlowMsgStarting(
        selectedApp.name,
      ),
      AppFlowSessionStatus.active => l10n.appFlowMsgActive(
        selectedApp.name,
        displayTargetName ?? '',
      ),
      AppFlowSessionStatus.partial =>
        (session != null && session.coverageNote.isNotEmpty)
            ? '${l10n.appFlowMsgPartial(session.uncoveredUdpCount, session.failedChildCount)} (${session.coverageNote})'
            : l10n.appFlowMsgPartial(
                session?.uncoveredUdpCount ?? 0,
                session?.failedChildCount ?? 0,
              ),
      AppFlowSessionStatus.stopping => l10n.appFlowMsgStopping,
      AppFlowSessionStatus.failed => l10n.appFlowMsgFailed(
        session?.errorCode.isNotEmpty == true
            ? session!.errorCode
            : 'unknown',
      ),
    };

    final metrics = _buildMetrics(
      l10n: l10n,
      qx: qx,
      session: session,
      nodeBg: nodeBg,
      nodeBorder: nodeBorder,
      onOpenDetails: () => _openCoverageDetailsDialog(selectedApp),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: bgGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: LayoutBuilder(
              builder: (context, inner) {
                final compact = inner.maxWidth < 760;
                final appBox = _buildAppEndpointBox(
                  app: selectedApp,
                  qx: qx,
                  bg: nodeBg,
                  border: nodeBorder,
                  l10n: l10n,
                );
                final bridge = _buildBridgeWidget(
                  status: status,
                  color: bridgeColor,
                  label: bridgeLabel,
                  qx: qx,
                );
                final egressBox = _buildEgressEndpointBox(
                  targetName: displayTargetName,
                  targetOption: displayTarget,
                  pendingTarget: pendingNextTarget
                      ? selectedApp.targetProxy
                      : null,
                  qx: qx,
                  bg: nodeBg,
                  border: nodeBorder,
                  l10n: l10n,
                );
                final actionWidget = _buildPrimaryAction(
                  app: selectedApp,
                  session: session,
                  canStart:
                      mihomoRunning &&
                      selectedApp.targetProxy != null &&
                      _findTarget(targets, selectedApp.targetProxy!) != null,
                  qx: qx,
                  l10n: l10n,
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      appBox,
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Center(child: bridge),
                      ),
                      egressBox,
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: actionWidget,
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 5, child: appBox),
                    const SizedBox(width: 12),
                    SizedBox(width: 168, child: bridge),
                    const SizedBox(width: 12),
                    Expanded(flex: 5, child: egressBox),
                    const SizedBox(width: 14),
                    actionWidget,
                  ],
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: qx.separator.withValues(alpha: 0.55),
                ),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _statusIcon(status),
                      size: 14,
                      color: status == AppFlowSessionStatus.stopped
                          ? qx.textTertiary
                          : bridgeColor,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        statusMessage,
                        style: TextStyle(
                          fontSize: 12,
                          color: status == AppFlowSessionStatus.failed
                              ? qx.danger
                              : qx.textSecondary,
                          fontWeight: status == AppFlowSessionStatus.failed
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
                if (metrics.isNotEmpty)
                  Wrap(spacing: 6, runSpacing: 6, children: metrics),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppEndpointBox({
    required AppFlowApp app,
    required QuanXColors qx,
    required Color bg,
    required Color border,
    required AppLocalizations l10n,
  }) {
    return _HoverableAppEndpointBox(
      app: app,
      qx: qx,
      bg: bg,
      border: border,
      copyTooltip: l10n.appFlowCopyPath,
      onCopyPath: () => _copyPath(app.executablePath),
    );
  }

  Widget _buildEgressEndpointBox({
    required String? targetName,
    required AppFlowTargetOption? targetOption,
    required String? pendingTarget,
    required QuanXColors qx,
    required Color bg,
    required Color border,
    required AppLocalizations l10n,
  }) {
    final hasTarget = targetName != null && targetName.isNotEmpty;
    final kind = targetOption?.kind ?? AppFlowTargetKind.group;
    final iconColor = !hasTarget
        ? qx.textTertiary
        : switch (kind) {
            AppFlowTargetKind.group => qx.accent,
            AppFlowTargetKind.node => qx.info,
            AppFlowTargetKind.direct => qx.success,
            AppFlowTargetKind.reject => qx.danger,
          };

    final subtitle = !hasTarget
        ? l10n.appFlowSelectEgressPrompt
        : targetOption != null
        ? _formatTargetSubtitle(targetOption, l10n)
        : l10n.appFlowHintTargetMissing(targetName);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasTarget ? border : qx.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_targetIcon(kind), size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        hasTarget ? targetName : l10n.appFlowUnsetEgress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: hasTarget ? qx.textPrimary : qx.textSecondary,
                        ),
                      ),
                    ),
                    if (pendingTarget != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: qx.warning.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          l10n.appFlowNextRunChange(pendingTarget),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: qx.warning,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: (hasTarget && targetOption == null)
                        ? qx.danger
                        : qx.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBridgeWidget({
    required AppFlowSessionStatus status,
    required Color color,
    required String label,
    required QuanXColors qx,
  }) {
    final isSpinner =
        status == AppFlowSessionStatus.starting ||
        status == AppFlowSessionStatus.stopping;
    final lineColor = status == AppFlowSessionStatus.stopped
        ? qx.separator
        : color.withValues(alpha: 0.55);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: status == AppFlowSessionStatus.stopped
                ? qx.surface
                : color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: status == AppFlowSessionStatus.stopped
                  ? qx.separator
                  : color.withValues(alpha: 0.32),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSpinner)
                SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: color,
                  ),
                )
              else
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: status == AppFlowSessionStatus.stopped
                        ? qx.textTertiary
                        : color,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: status == AppFlowSessionStatus.stopped
                        ? qx.textSecondary
                        : color,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Container(height: 2, color: lineColor)),
            Icon(
              QuanXIcons.chevronRight,
              size: 14,
              color: status == AppFlowSessionStatus.stopped
                  ? qx.textTertiary
                  : color,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPrimaryAction({
    required AppFlowApp app,
    required AppFlowSessionState? session,
    required bool canStart,
    required QuanXColors qx,
    required AppLocalizations l10n,
  }) {
    final status = session?.status ?? AppFlowSessionStatus.stopped;
    return switch (status) {
      AppFlowSessionStatus.stopped => FilledButton.icon(
        onPressed: canStart
            ? () => ref.read(appFlowSessionsProvider.notifier).startApp(app.id)
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: qx.accent,
          foregroundColor: qx.onAccent,
          minimumSize: const Size(98, 38),
        ),
        icon: const Icon(QuanXIcons.play, size: 15),
        label: Text(l10n.appFlowActionStart),
      ),
      AppFlowSessionStatus.starting => FilledButton.icon(
        onPressed: null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(98, 38),
        ),
        icon: const SizedBox(
          width: 13,
          height: 13,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: Text(l10n.appFlowActionStarting),
      ),
      AppFlowSessionStatus.active ||
      AppFlowSessionStatus.partial => OutlinedButton.icon(
        onPressed: () => _confirmAndStopApp(app),
        style: OutlinedButton.styleFrom(
          foregroundColor: qx.danger,
          backgroundColor: qx.surface,
          side: BorderSide(color: qx.danger.withValues(alpha: 0.35)),
          minimumSize: const Size(98, 38),
        ),
        icon: const Icon(QuanXIcons.square, size: 13),
        label: Text(l10n.appFlowActionStop),
      ),
      AppFlowSessionStatus.stopping => OutlinedButton.icon(
        onPressed: null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(98, 38),
        ),
        icon: const SizedBox(
          width: 13,
          height: 13,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: Text(l10n.appFlowActionStopping),
      ),
      AppFlowSessionStatus.failed => FilledButton.icon(
        onPressed: canStart
            ? () => ref.read(appFlowSessionsProvider.notifier).startApp(app.id)
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: qx.accent,
          foregroundColor: qx.onAccent,
          minimumSize: const Size(98, 38),
        ),
        icon: const Icon(QuanXIcons.refreshCw, size: 14),
        label: Text(l10n.appFlowActionRetry),
      ),
    };
  }

  List<Widget> _buildMetrics({
    required AppLocalizations l10n,
    required QuanXColors qx,
    required AppFlowSessionState? session,
    required Color nodeBg,
    required Color nodeBorder,
    required VoidCallback onOpenDetails,
  }) {
    if (session == null) return const [];
    final items = <Widget>[];

    Widget pill(String text, {Color? fg, Color? bg, Color? border}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg ?? nodeBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: border ?? nodeBorder),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: fg ?? qx.textSecondary,
          ),
        ),
      );
    }

    if (session.status == AppFlowSessionStatus.active ||
        session.status == AppFlowSessionStatus.partial) {
      if (session.rootPid > 0) {
        items.add(pill(l10n.appFlowMetricPid(session.rootPid)));
      }
      if (!session.rootAlive && session.managedProcessCount > 0) {
        items.add(pill(l10n.appFlowMetricChildrenOnly, fg: qx.info));
      }
      if (session.managedProcessCount > 0) {
        items.add(pill(l10n.appFlowMetricProcs(session.managedProcessCount)));
      }
      items.add(
        pill(
          l10n.appFlowMetricProxied(session.proxiedTcpCount),
          fg: qx.success,
        ),
      );
      final uncovered = session.uncoveredUdpCount + session.failedChildCount;
      if (uncovered > 0) {
        items.add(
          _InteractiveUncoveredPill(
            key: const Key('appflow_uncovered_pill'),
            label: l10n.appFlowMetricUncovered(uncovered),
            tooltip: l10n.appFlowViewDetails,
            warningColor: qx.warning,
            onTap: onOpenDetails,
          ),
        );
      }
    } else if (session.status == AppFlowSessionStatus.failed) {
      items.add(pill(l10n.appFlowMetricCleaned, fg: qx.success));
      items.add(pill(l10n.appFlowMetricNoDirect));
    }
    return items;
  }

  Widget _buildAppsCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required QuanXColors qx,
    required List<AppFlowApp> apps,
    required AppFlowApp? selectedApp,
    required Map<String, AppFlowSessionState> sessions,
  }) {
    final query = _appQuery.trim().toLowerCase();
    final filtered = apps.where((a) {
      if (query.isEmpty) return true;
      return a.name.toLowerCase().contains(query) ||
          a.executablePath.toLowerCase().contains(query);
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: qx.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: qx.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                _CardIconTile(icon: QuanXIcons.monitor, qx: qx),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.appFlowAppsTitle,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: qx.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _CountBadge(count: filtered.length, qx: qx),
                        ],
                      ),
                      Text(
                        l10n.appFlowAppsSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: qx.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _openAddAppDialog,
                  style: FilledButton.styleFrom(
                    backgroundColor: qx.accent.withValues(alpha: 0.12),
                    foregroundColor: qx.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  icon: const Icon(QuanXIcons.plus, size: 14),
                  label: Text(
                    l10n.appFlowAddApp,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: _SearchField(
              controller: _appSearchController,
              hint: l10n.appFlowSearchApps,
              qx: qx,
              onChanged: (value) {
                setState(() => _appQuery = value);
              },
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyPane(
                    icon: apps.isEmpty ? QuanXIcons.plus : QuanXIcons.search,
                    title: apps.isEmpty
                        ? l10n.appFlowNoAppsTitle
                        : l10n.appFlowNoMatchingApps,
                    subtitle: apps.isEmpty ? l10n.appFlowNoAppsHint : '',
                    qx: qx,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final app = filtered[index];
                      final isSelected = selectedApp?.id == app.id;
                      final sess = sessions[app.id];
                      final status =
                          sess?.status ?? AppFlowSessionStatus.stopped;
                      final targetLabel = app.targetProxy;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Tooltip(
                          message: app.executablePath,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Material(
                            color: isSelected
                                ? qx.accent.withValues(alpha: 0.10)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                ref
                                    .read(appFlowSelectedAppIdProvider.notifier)
                                    .select(app.id);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? qx.accent.withValues(alpha: 0.30)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _AppAvatar(
                                      name: app.name,
                                      executablePath: app.executablePath,
                                      colorValue: app.colorValue,
                                      size: 32,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        app.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: qx.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (status != AppFlowSessionStatus.stopped)
                                      Padding(
                                        padding: const EdgeInsets.only(right: 5),
                                        child: _StatusPill(
                                          status: status,
                                          l10n: l10n,
                                          qx: qx,
                                        ),
                                      ),
                                    Container(
                                      constraints: const BoxConstraints(
                                        maxWidth: 112,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? qx.surface
                                            : qx.surfaceElevated,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isSelected
                                              ? qx.accent.withValues(alpha: 0.30)
                                              : qx.separator,
                                        ),
                                      ),
                                      child: Text(
                                        targetLabel != null
                                            ? '→ $targetLabel'
                                            : l10n.appFlowUnsetEgress,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: targetLabel != null
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: targetLabel == null
                                              ? qx.textTertiary
                                              : isSelected
                                              ? qx.accent
                                              : qx.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (status == AppFlowSessionStatus.stopped ||
                                        status == AppFlowSessionStatus.failed)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: Tooltip(
                                          message: l10n.appFlowRemoveApp,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            onTap: () {
                                              ref
                                                  .read(
                                                    appFlowAppsProvider.notifier,
                                                  )
                                                  .removeApp(app.id);
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Icon(
                                                QuanXIcons.trash2,
                                                size: 13,
                                                color: qx.textTertiary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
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

  Widget _buildEgressCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required QuanXColors qx,
    required AppFlowApp? selectedApp,
    required AppFlowSessionState? session,
    required List<AppFlowTargetOption> targets,
    required bool mihomoRunning,
  }) {
    final q = _egressQuery.trim().toLowerCase();
    bool matches(AppFlowTargetOption item) {
      if (_egressFilter == _EgressFilter.group &&
          item.kind == AppFlowTargetKind.node) {
        return false;
      }
      if (_egressFilter == _EgressFilter.node &&
          item.kind != AppFlowTargetKind.node) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q);
    }

    final groupItems = targets
        .where((t) => t.kind != AppFlowTargetKind.node && matches(t))
        .toList();
    final nodeItems = targets
        .where((t) => t.kind == AppFlowTargetKind.node && matches(t))
        .toList();

    final selectedTargetName = selectedApp?.targetProxy;
    final selectedTargetOption = selectedTargetName != null
        ? _findTarget(targets, selectedTargetName)
        : null;

    Widget? contextHint;
    if (selectedApp != null && selectedTargetName != null) {
      if (selectedTargetOption == null) {
        contextHint = _InlineNotice(
          icon: QuanXIcons.triangleAlert,
          text: l10n.appFlowHintTargetMissing(selectedTargetName),
          color: qx.danger,
        );
      } else if (session != null &&
          session.isRunning &&
          selectedTargetName != session.activeTargetProxy) {
        contextHint = _InlineNotice(
          icon: QuanXIcons.clock,
          text: l10n.appFlowHintPendingChange(selectedTargetName),
          color: qx.warning,
        );
      } else if (selectedTargetOption.kind == AppFlowTargetKind.direct) {
        contextHint = _InlineNotice(
          icon: QuanXIcons.externalLink,
          text: l10n.appFlowHintDirect,
          color: qx.textSecondary,
        );
      } else if (selectedTargetOption.kind == AppFlowTargetKind.reject) {
        contextHint = _InlineNotice(
          icon: QuanXIcons.ban,
          text: l10n.appFlowHintReject,
          color: qx.danger,
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: qx.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: qx.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                _CardIconTile(icon: QuanXIcons.squareStack, qx: qx),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.appFlowEgressTitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: qx.textPrimary,
                        ),
                      ),
                      Text(
                        selectedApp != null
                            ? l10n.appFlowEgressSubtitleFor(selectedApp.name)
                            : l10n.appFlowEgressSubtitleEmpty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: qx.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: mihomoRunning
                      ? l10n.delayTest
                      : l10n.speedTestInactive,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: (!mihomoRunning ||
                            _batchTestingDelays ||
                            (nodeItems.isEmpty &&
                                groupItems
                                    .where(
                                      (g) => g.kind == AppFlowTargetKind.group,
                                    )
                                    .isEmpty))
                        ? null
                        : () {
                            final testable = nodeItems.isNotEmpty
                                ? nodeItems
                                : groupItems
                                      .where(
                                        (g) =>
                                            g.kind == AppFlowTargetKind.group,
                                      )
                                      .toList();
                            _runBatchDelayTest(testable);
                          },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: qx.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: qx.separator),
                      ),
                      child: Center(
                        child: _batchTestingDelays
                            ? SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: qx.accent,
                                ),
                              )
                            : Icon(
                                QuanXIcons.zap,
                                size: 13,
                                color: mihomoRunning
                                    ? qx.accent
                                    : qx.textTertiary,
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _FilterSegmented(
                  value: _egressFilter,
                  qx: qx,
                  l10n: l10n,
                  onChanged: (next) {
                    setState(() => _egressFilter = next);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: _SearchField(
              controller: _egressSearchController,
              hint: l10n.appFlowSearchEgress,
              qx: qx,
              onChanged: (value) {
                setState(() => _egressQuery = value);
              },
            ),
          ),
          if (contextHint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: contextHint,
            ),
          Expanded(
            child: (groupItems.isEmpty && nodeItems.isEmpty)
                ? _EmptyPane(
                    icon: QuanXIcons.search,
                    title: l10n.noData,
                    subtitle: '',
                    qx: qx,
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    children: [
                      if (groupItems.isNotEmpty) ...[
                        _SectionHeader(label: l10n.appFlowGroupSection, qx: qx),
                        for (final item in groupItems)
                          _buildEgressRow(
                            context: context,
                            option: item,
                            selected: selectedTargetName == item.name,
                            enabled: selectedApp != null,
                            mihomoRunning: mihomoRunning,
                            qx: qx,
                            l10n: l10n,
                            onTap: selectedApp == null
                                ? null
                                : () {
                                    ref
                                        .read(appFlowAppsProvider.notifier)
                                        .setTargetProxy(
                                          selectedApp.id,
                                          item.name,
                                        );
                                  },
                          ),
                      ],
                      if (nodeItems.isNotEmpty) ...[
                        _SectionHeader(label: l10n.appFlowNodeSection, qx: qx),
                        for (final item in nodeItems)
                          _buildEgressRow(
                            context: context,
                            option: item,
                            selected: selectedTargetName == item.name,
                            enabled: selectedApp != null,
                            mihomoRunning: mihomoRunning,
                            qx: qx,
                            l10n: l10n,
                            onTap: selectedApp == null
                                ? null
                                : () {
                                    ref
                                        .read(appFlowAppsProvider.notifier)
                                        .setTargetProxy(
                                          selectedApp.id,
                                          item.name,
                                        );
                                  },
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEgressRow({
    required BuildContext context,
    required AppFlowTargetOption option,
    required bool selected,
    required bool enabled,
    required bool mihomoRunning,
    required QuanXColors qx,
    required AppLocalizations l10n,
    required VoidCallback? onTap,
  }) {
    final kindColor = switch (option.kind) {
      AppFlowTargetKind.group => qx.accent,
      AppFlowTargetKind.node => qx.info,
      AppFlowTargetKind.direct => qx.success,
      AppFlowTargetKind.reject => qx.danger,
    };
    final kindLabel = switch (option.kind) {
      AppFlowTargetKind.group => l10n.appFlowKindGroup,
      AppFlowTargetKind.node => l10n.appFlowKindNode,
      AppFlowTargetKind.direct => 'DIRECT',
      AppFlowTargetKind.reject => 'REJECT',
    };
    final supportsProbes =
        option.kind == AppFlowTargetKind.node ||
        option.kind == AppFlowTargetKind.group;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected
            ? qx.accent.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: enabled ? onTap : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? qx.accent.withValues(alpha: 0.30)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? qx.accent : qx.separator,
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? Center(
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: qx.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: qx.textPrimary,
                        ),
                      ),
                      Text(
                        option.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: qx.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: kindColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    kindLabel,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: kindColor,
                    ),
                  ),
                ),
                if (supportsProbes) ...[
                  const SizedBox(width: 6),
                  ProxyRiskBadge(
                    proxyName: option.name,
                    onPressed: () {
                      openNodeQualityDialog(context, ref, option.name);
                    },
                  ),
                  ProxyQualityButton(proxyName: option.name, size: 14),
                  const SizedBox(width: 2),
                  _AppFlowEgressDelay(
                    proxyName: option.name,
                    proxyType: option.subtitle,
                    enabled: mihomoRunning,
                    qx: qx,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScopeDisclosure({
    required BuildContext context,
    required AppLocalizations l10n,
    required QuanXColors qx,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: qx.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: qx.separator),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              setState(() => _scopeExpanded = !_scopeExpanded);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              child: Row(
                children: [
                  Icon(QuanXIcons.info, size: 15, color: qx.textTertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.appFlowScopeHint,
                      style: TextStyle(
                        fontSize: 12,
                        color: qx.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    l10n.appFlowScopeToggle,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: qx.accent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _scopeExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      QuanXIcons.chevronDown,
                      size: 14,
                      color: qx.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_scopeExpanded)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: qx.surfaceElevated,
                border: Border(top: BorderSide(color: qx.separator)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, c) {
                      final supportedCol = _ScopeColumn(
                        title: l10n.appFlowScopeSupportedTitle,
                        titleColor: qx.success,
                        headerIcon: QuanXIcons.circleCheck,
                        bulletIcon: QuanXIcons.check,
                        bulletColor: qx.success,
                        items: [
                          l10n.appFlowScopeSupported1,
                          l10n.appFlowScopeSupported2,
                          l10n.appFlowScopeSupported3,
                        ],
                        qx: qx,
                      );
                      final unsupportedCol = _ScopeColumn(
                        title: l10n.appFlowScopeUnsupportedTitle,
                        titleColor: qx.textSecondary,
                        headerIcon: QuanXIcons.circleAlert,
                        bulletIcon: QuanXIcons.x,
                        bulletColor: qx.textTertiary,
                        items: [
                          l10n.appFlowScopeUnsupported1,
                          l10n.appFlowScopeUnsupported2,
                          l10n.appFlowScopeUnsupported3,
                          l10n.appFlowScopeUnsupported4,
                        ],
                        qx: qx,
                      );
                      if (c.maxWidth >= 640) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: supportedCol),
                            Container(
                              width: 1,
                              height: 112,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              color: qx.separator,
                            ),
                            Expanded(child: unsupportedCol),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          supportedCol,
                          const SizedBox(height: 12),
                          unsupportedCol,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: qx.separator),
                  const SizedBox(height: 9),
                  Text(
                    l10n.appFlowScopeDisclaimer,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: qx.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  AppFlowTargetOption? _findTarget(
    List<AppFlowTargetOption> targets,
    String name,
  ) {
    for (final t in targets) {
      if (t.name == name) return t;
    }
    return null;
  }

  String _formatTargetSubtitle(
    AppFlowTargetOption option,
    AppLocalizations l10n,
  ) {
    final kindLabel = switch (option.kind) {
      AppFlowTargetKind.group => l10n.appFlowKindGroup,
      AppFlowTargetKind.node => l10n.appFlowKindNode,
      AppFlowTargetKind.direct => 'DIRECT',
      AppFlowTargetKind.reject => 'REJECT',
    };
    final parts = <String>[
      kindLabel,
      if (option.subtitle.isNotEmpty && option.subtitle != kindLabel)
        option.subtitle,
      if (option.delay != null && option.delay! > 0) '${option.delay} ms',
    ];
    return parts.join(' · ');
  }

  IconData _targetIcon(AppFlowTargetKind kind) {
    return switch (kind) {
      AppFlowTargetKind.group => QuanXIcons.squareStack,
      AppFlowTargetKind.node => QuanXIcons.server,
      AppFlowTargetKind.direct => QuanXIcons.externalLink,
      AppFlowTargetKind.reject => QuanXIcons.ban,
    };
  }

  Color _statusColor(AppFlowSessionStatus status, QuanXColors qx) {
    return switch (status) {
      AppFlowSessionStatus.stopped => qx.textSecondary,
      AppFlowSessionStatus.starting ||
      AppFlowSessionStatus.stopping => qx.accent,
      AppFlowSessionStatus.active => qx.success,
      AppFlowSessionStatus.partial => qx.warning,
      AppFlowSessionStatus.failed => qx.danger,
    };
  }

  IconData _statusIcon(AppFlowSessionStatus status) {
    return switch (status) {
      AppFlowSessionStatus.stopped => QuanXIcons.info,
      AppFlowSessionStatus.starting ||
      AppFlowSessionStatus.stopping => QuanXIcons.clock,
      AppFlowSessionStatus.active => QuanXIcons.circleCheck,
      AppFlowSessionStatus.partial ||
      AppFlowSessionStatus.failed => QuanXIcons.triangleAlert,
    };
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color dotColor;
  final Color textColor;

  const _StatusChip({
    required this.label,
    required this.dotColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final qx = context.quanX;
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: qx.surface,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: qx.separator),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppAvatar extends ConsumerWidget {
  final String name;
  final String executablePath;
  final int colorValue;
  final double size;

  const _AppAvatar({
    required this.name,
    required this.executablePath,
    required this.colorValue,
    required this.size,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iconBytes = ref
        .watch(appFlowExecutableIconProvider(executablePath))
        .asData
        ?.value;
    if (iconBytes != null && iconBytes.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: SizedBox(
          width: size,
          height: size,
          child: Image.memory(
            iconBytes,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _buildFallback(),
          ),
        ),
      );
    }
    return _buildFallback();
  }

  Widget _buildFallback() {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color(colorValue),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.44,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CardIconTile extends StatelessWidget {
  final IconData icon;
  final QuanXColors qx;

  const _CardIconTile({required this.icon, required this.qx});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: qx.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 15, color: qx.accent),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final QuanXColors qx;

  const _CountBadge({required this.count, required this.qx});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: qx.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: qx.separator),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: qx.textTertiary,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final AppFlowSessionStatus status;
  final AppLocalizations l10n;
  final QuanXColors qx;

  const _StatusPill({
    required this.status,
    required this.l10n,
    required this.qx,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      AppFlowSessionStatus.stopped => (
        l10n.appFlowStatusStopped,
        qx.textTertiary,
      ),
      AppFlowSessionStatus.starting => (l10n.appFlowStatusStarting, qx.accent),
      AppFlowSessionStatus.active => (l10n.appFlowStatusActive, qx.success),
      AppFlowSessionStatus.partial => (l10n.appFlowStatusPartial, qx.warning),
      AppFlowSessionStatus.stopping => (l10n.appFlowStatusStopping, qx.accent),
      AppFlowSessionStatus.failed => (l10n.appFlowStatusFailed, qx.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final QuanXColors qx;
  final ValueChanged<String> onChanged;

  const _SearchField({
    required this.controller,
    required this.hint,
    required this.qx,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(fontSize: 12, color: qx.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: qx.surfaceElevated,
          hintText: hint,
          hintStyle: TextStyle(fontSize: 12, color: qx.textTertiary),
          prefixIcon: Icon(QuanXIcons.search, size: 14, color: qx.textTertiary),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  padding: EdgeInsets.zero,
                  iconSize: 13,
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: Icon(QuanXIcons.x, color: qx.textTertiary),
                ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: qx.accent.withValues(alpha: 0.4)),
          ),
        ),
      ),
    );
  }
}

class _FilterSegmented extends StatelessWidget {
  final _EgressFilter value;
  final QuanXColors qx;
  final AppLocalizations l10n;
  final ValueChanged<_EgressFilter> onChanged;

  const _FilterSegmented({
    required this.value,
    required this.qx,
    required this.l10n,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(_EgressFilter item, String label) {
      final active = value == item;
      return InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onChanged(item),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: active ? qx.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: active ? qx.accent : qx.textSecondary,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: qx.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: qx.separator),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab(_EgressFilter.all, l10n.appFlowFilterAll),
          tab(_EgressFilter.group, l10n.appFlowFilterGroups),
          tab(_EgressFilter.node, l10n.appFlowFilterNodes),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InlineNotice({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final QuanXColors qx;

  const _SectionHeader({required this.label, required this.qx});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: qx.textTertiary,
        ),
      ),
    );
  }
}

class _EmptyPane extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final QuanXColors qx;

  const _EmptyPane({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.qx,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: qx.textTertiary),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: qx.textSecondary,
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: qx.textTertiary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScopeColumn extends StatelessWidget {
  final String title;
  final Color titleColor;
  final IconData headerIcon;
  final IconData bulletIcon;
  final Color bulletColor;
  final List<String> items;
  final QuanXColors qx;

  const _ScopeColumn({
    required this.title,
    required this.titleColor,
    required this.headerIcon,
    required this.bulletIcon,
    required this.bulletColor,
    required this.items,
    required this.qx,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(headerIcon, size: 13, color: titleColor),
            const SizedBox(width: 5),
            Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(bulletIcon, size: 12, color: bulletColor),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: qx.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StopConfirmDialog extends StatelessWidget {
  final String title;
  final String body;
  final String note;
  final String confirmLabel;

  const _StopConfirmDialog({
    required this.title,
    required this.body,
    required this.note,
    required this.confirmLabel,
  });

  @override
  Widget build(BuildContext context) {
    final qx = context.quanX;
    final l10n = context.appLocalizations;
    return CommonDialog(
      title: title,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: qx.danger,
            foregroundColor: Colors.white,
          ),
          child: Text(confirmLabel),
        ),
      ],
      child: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: qx.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: qx.warning.withValues(alpha: 0.28)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(QuanXIcons.triangleAlert, size: 16, color: qx.warning),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      body,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: qx.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              note,
              style: TextStyle(
                fontSize: 11.5,
                color: qx.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddAppFlowDialog extends StatefulWidget {
  final AppFlowBackend backend;

  const _AddAppFlowDialog({required this.backend});

  @override
  State<_AddAppFlowDialog> createState() => _AddAppFlowDialogState();
}

class _AddAppFlowDialogState extends State<_AddAppFlowDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<AppFlowDiscoveredApp> _discovered = const [];
  bool _loading = true;
  String _query = '';
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _scanInstalled();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scanInstalled() async {
    try {
      final list = await widget.backend.discoverInstalledApps();
      if (!mounted) return;
      setState(() {
        _discovered = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _discovered = const [];
        _loading = false;
      });
    }
  }

  Future<void> _browseExe() async {
    setState(() => _errorText = null);
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['exe'],
    );
    final rawPath = picked?.path;
    if (rawPath == null || rawPath.isEmpty || !mounted) return;

    final l10n = context.appLocalizations;
    final info = await widget.backend.inspectExecutable(rawPath);
    if (!mounted) return;
    if (!info.exists) {
      setState(() => _errorText = l10n.appFlowErrFileNotFound);
      return;
    }
    if (info.errorCode == 'excluded_binary') {
      setState(() => _errorText = l10n.appFlowErrExcludedBinary);
      return;
    }
    if (!info.supportedX64) {
      setState(() => _errorText = l10n.appFlowErrUnsupportedArch(info.arch));
      return;
    }

    final path = info.canonicalPath.isNotEmpty ? info.canonicalPath : rawPath;
    final name = info.displayName.isNotEmpty ? info.displayName : rawPath;
    Navigator.of(context).pop(
      AppFlowApp(
        id: '',
        name: name,
        executablePath: path,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qx = context.quanX;
    final l10n = context.appLocalizations;
    final q = _query.trim().toLowerCase();
    final filtered = _discovered.where((item) {
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.executablePath.toLowerCase().contains(q);
    }).toList();

    return CommonDialog(
      title: l10n.appFlowAddDialogTitle,
      actions: [
        OutlinedButton.icon(
          onPressed: _browseExe,
          icon: const Icon(QuanXIcons.folderOpen, size: 14),
          label: Text(l10n.appFlowBrowseExe),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
      child: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SearchField(
              controller: _searchController,
              hint: l10n.appFlowSearchApps,
              qx: qx,
              onChanged: (value) => setState(() => _query = value),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              _InlineNotice(
                icon: QuanXIcons.triangleAlert,
                text: _errorText!,
                color: qx.danger,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  l10n.appFlowScanInstalled,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: qx.textTertiary,
                  ),
                ),
                if (!_loading) ...[
                  const SizedBox(width: 6),
                  _CountBadge(count: filtered.length, qx: qx),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _loading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.appFlowScanningApps,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: qx.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : filtered.isEmpty
                  ? _EmptyPane(
                      icon: QuanXIcons.monitor,
                      title: l10n.appFlowNoDiscoveredApps,
                      subtitle: '',
                      qx: qx,
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final displaySubtitle = item.publisher.trim().isNotEmpty
                            ? item.publisher.trim()
                            : p.windows.basename(item.executablePath);
                        return Tooltip(
                          message: item.executablePath,
                          waitDuration: const Duration(milliseconds: 400),
                          child: ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                            leading: _AppAvatar(
                              name: item.name,
                              executablePath: item.executablePath,
                              colorValue: AppFlowApp.defaultColorForName(
                                item.name,
                              ),
                              size: 30,
                            ),
                            title: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: qx.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              displaySubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: qx.textTertiary,
                              ),
                            ),
                            trailing: Icon(
                              QuanXIcons.plus,
                              size: 14,
                              color: qx.accent,
                            ),
                            onTap: () {
                              Navigator.of(context).pop(
                                AppFlowApp(
                                  id: '',
                                  name: item.name,
                                  executablePath: item.executablePath,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverableAppEndpointBox extends StatefulWidget {
  final AppFlowApp app;
  final QuanXColors qx;
  final Color bg;
  final Color border;
  final String copyTooltip;
  final VoidCallback onCopyPath;

  const _HoverableAppEndpointBox({
    required this.app,
    required this.qx,
    required this.bg,
    required this.border,
    required this.copyTooltip,
    required this.onCopyPath,
  });

  @override
  State<_HoverableAppEndpointBox> createState() =>
      _HoverableAppEndpointBoxState();
}

class _HoverableAppEndpointBoxState extends State<_HoverableAppEndpointBox> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final exeName = p.windows.basename(widget.app.executablePath);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.app.executablePath,
        waitDuration: const Duration(milliseconds: 350),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.border),
          ),
          child: Row(
            children: [
              _AppAvatar(
                name: widget.app.name,
                executablePath: widget.app.executablePath,
                colorValue: widget.app.colorValue,
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: widget.qx.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _hovered ? widget.app.executablePath : exeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: FontFamily.jetBrainsMono.value,
                              color: widget.qx.textTertiary,
                            ),
                          ),
                        ),
                        if (_hovered) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: widget.copyTooltip,
                            child: InkWell(
                              onTap: widget.onCopyPath,
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  QuanXIcons.copy,
                                  size: 12,
                                  color: widget.qx.textTertiary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppFlowEgressDelay extends ConsumerWidget {
  final String proxyName;
  final String proxyType;
  final bool enabled;
  final QuanXColors qx;

  const _AppFlowEgressDelay({
    required this.proxyName,
    required this.proxyType,
    required this.enabled,
    required this.qx,
  });

  void _triggerTest() {
    if (!enabled) return;
    proxyDelayTest(Proxy(name: proxyName, type: proxyType));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.appLocalizations;
    final delay = ref.watch(delayProvider(proxyName: proxyName));
    return SizedBox(
      width: 52,
      height: 20,
      child: Align(
        alignment: Alignment.centerRight,
        child: delay == 0
            ? SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: qx.accent,
                ),
              )
            : delay == null
            ? Tooltip(
                message: enabled
                    ? l10n.speedTestTapToRun
                    : l10n.speedTestInactive,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: enabled ? _triggerTest : null,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      QuanXIcons.zap,
                      size: 13,
                      color: enabled ? qx.textTertiary : qx.separator,
                    ),
                  ),
                ),
              )
            : Tooltip(
                message: enabled
                    ? l10n.speedTestTapToRun
                    : l10n.speedTestInactive,
                child: GestureDetector(
                  onTap: enabled ? _triggerTest : null,
                  child: Text(
                    delay > 0 ? '$delay ms' : 'Timeout',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontFamily: FontFamily.jetBrainsMono.value,
                      fontWeight: FontWeight.w600,
                      color: utils.getDelayColor(delay),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _InteractiveUncoveredPill extends StatefulWidget {
  final String label;
  final String tooltip;
  final Color warningColor;
  final VoidCallback onTap;

  const _InteractiveUncoveredPill({
    super.key,
    required this.label,
    required this.tooltip,
    required this.warningColor,
    required this.onTap,
  });

  @override
  State<_InteractiveUncoveredPill> createState() =>
      _InteractiveUncoveredPillState();
}

class _InteractiveUncoveredPillState extends State<_InteractiveUncoveredPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: widget.warningColor.withValues(
                  alpha: _hovered ? 0.24 : 0.14,
                ),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: widget.warningColor.withValues(
                    alpha: _hovered ? 0.55 : 0.32,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.warningColor,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    QuanXIcons.chevronRight,
                    size: 11,
                    color: widget.warningColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _CoverageDetailsTab { issues, all }

class _AppFlowCoverageDetailsDialog extends ConsumerStatefulWidget {
  final AppFlowApp app;
  final VoidCallback onOpenAppLogs;

  const _AppFlowCoverageDetailsDialog({
    required this.app,
    required this.onOpenAppLogs,
  });

  @override
  ConsumerState<_AppFlowCoverageDetailsDialog> createState() =>
      _AppFlowCoverageDetailsDialogState();
}

class _AppFlowCoverageDetailsDialogState
    extends ConsumerState<_AppFlowCoverageDetailsDialog> {
  _CoverageDetailsTab _tab = _CoverageDetailsTab.issues;

  String _explainReason(AppLocalizations l10n, String? reason) {
    return switch (reason) {
      'child_unsupported_arch' => l10n.appFlowDetailsReasonUnsupportedArch,
      'child_access_denied' => l10n.appFlowDetailsReasonAccessDenied,
      'child_pid_mismatch' => l10n.appFlowDetailsReasonPidMismatch,
      _ => l10n.appFlowDetailsReasonHookFailed,
    };
  }

  String _buildDiagnosticSummary(AppFlowSessionState session) {
    final buffer = StringBuffer()
      ..writeln('AppFlow Coverage Details')
      ..writeln('App: ${widget.app.name}')
      ..writeln('Executable: ${widget.app.executablePath}')
      ..writeln('Root PID: ${session.rootPid}')
      ..writeln('Managed processes: ${session.managedProcessCount}')
      ..writeln('Proxied TCP: ${session.proxiedTcpCount}')
      ..writeln('Blocked/unmanaged children: ${session.failedChildCount}')
      ..writeln('Uncovered UDP/QUIC: ${session.uncoveredUdpCount}');
    if (session.coverageNote.isNotEmpty) {
      buffer.writeln('Latest note: ${session.coverageNote}');
    }
    if (session.recentEvents.isNotEmpty) {
      buffer.writeln('Events:');
      for (final ev in session.recentEvents) {
        buffer.writeln('  [${ev.level}] ${ev.message}');
      }
    }
    return buffer.toString().trimRight();
  }

  ({String? image, String? reason}) _parseCoverageNote(String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      return (image: null, reason: null);
    }
    final colon = trimmed.lastIndexOf(':');
    if (colon <= 0 || colon >= trimmed.length - 1) {
      return (image: null, reason: trimmed);
    }
    return (
      image: trimmed.substring(0, colon),
      reason: trimmed.substring(colon + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final qx = context.quanX;
    final session =
        ref.watch(
          appFlowSessionsProvider.select((map) => map[widget.app.id]),
        ) ??
        AppFlowSessionState(appId: widget.app.id);
    final allEvents = session.recentEvents.reversed.toList();
    final issueEvents = allEvents.where((ev) => ev.isIssue).toList();
    final effectiveTab = _tab == _CoverageDetailsTab.issues &&
            issueEvents.isEmpty &&
            allEvents.isNotEmpty
        ? _CoverageDetailsTab.all
        : _tab;
    final visibleEvents = effectiveTab == _CoverageDetailsTab.issues
        ? issueEvents
        : allEvents;
    final exeName = p.windows.basename(widget.app.executablePath);
    final parsedNote = _parseCoverageNote(session.coverageNote);

    return QuanXDialog(
      icon: QuanXIcons.triangleAlert,
      color: qx.warning,
      title: l10n.appFlowDetailsTitle,
      subtitle: '${widget.app.name} · $exeName',
      maxWidth: 600,
      maxHeight: 640,
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(
              ClipboardData(text: _buildDiagnosticSummary(session)),
            );
            globalState.showNotifier(l10n.appFlowDetailsCopied);
          },
          icon: const Icon(QuanXIcons.copy, size: 14),
          label: Text(l10n.appFlowDetailsCopy),
        ),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onOpenAppLogs();
          },
          style: FilledButton.styleFrom(
            backgroundColor: qx.accent,
            foregroundColor: qx.onAccent,
          ),
          icon: const Icon(QuanXIcons.scrollText, size: 14),
          label: Text(l10n.appFlowDetailsOpenLogs),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.appFlowDetailsClose),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (session.failedChildCount > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: qx.info.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: qx.info.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        QuanXIcons.shield,
                        size: 15,
                        color: qx.info,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.appFlowDetailsFailClosedBanner,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: qx.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: _DetailsStatTile(
                    label: l10n.appFlowDetailsStatUnmanaged,
                    value: '${session.failedChildCount}',
                    valueColor: session.failedChildCount > 0
                        ? qx.warning
                        : qx.textPrimary,
                    qx: qx,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DetailsStatTile(
                    label: l10n.appFlowDetailsStatUdp,
                    value: '${session.uncoveredUdpCount}',
                    valueColor: session.uncoveredUdpCount > 0
                        ? qx.warning
                        : qx.textPrimary,
                    qx: qx,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DetailsStatTile(
                    label: l10n.appFlowDetailsStatManaged,
                    value: '${session.managedProcessCount}',
                    valueColor: qx.textPrimary,
                    qx: qx,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DetailsStatTile(
                    label: l10n.appFlowDetailsStatProxied,
                    value: '${session.proxiedTcpCount}',
                    valueColor: qx.success,
                    qx: qx,
                  ),
                ),
              ],
            ),
            if (session.coverageNote.isNotEmpty && issueEvents.isEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: qx.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: qx.warning.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          l10n.appFlowDetailsLatestNote,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: qx.warning,
                          ),
                        ),
                        const Spacer(),
                        if (parsedNote.reason != null)
                          _CodeBadge(
                            text: parsedNote.reason!,
                            color: qx.warning,
                          ),
                      ],
                    ),
                    if (parsedNote.image != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        parsedNote.image!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFamily: FontFamily.jetBrainsMono.value,
                          color: qx.textPrimary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _explainReason(l10n, parsedNote.reason),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: qx.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                _DetailsTabPill(
                  label: l10n.appFlowDetailsTabIssues(issueEvents.length),
                  selected: effectiveTab == _CoverageDetailsTab.issues,
                  color: qx.warning,
                  qx: qx,
                  onTap: () =>
                      setState(() => _tab = _CoverageDetailsTab.issues),
                ),
                const SizedBox(width: 8),
                _DetailsTabPill(
                  label: l10n.appFlowDetailsTabAll(allEvents.length),
                  selected: effectiveTab == _CoverageDetailsTab.all,
                  color: qx.accent,
                  qx: qx,
                  onTap: () => setState(() => _tab = _CoverageDetailsTab.all),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (visibleEvents.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: qx.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: qx.separator),
                ),
                child: Text(
                  l10n.appFlowDetailsEmpty,
                  style: TextStyle(fontSize: 12.5, color: qx.textTertiary),
                ),
              )
            else
              for (var i = 0; i < visibleEvents.length; i++) ...[
                _DetailsEventCard(
                  event: visibleEvents[i],
                  explanation: visibleEvents[i].isUnmanagedChild
                      ? _explainReason(l10n, visibleEvents[i].reason)
                      : visibleEvents[i].isUncoveredUdp
                      ? l10n.appFlowDetailsReasonUdpUncovered
                      : visibleEvents[i].isEnrolledChild
                      ? l10n.appFlowDetailsEnrolled
                      : null,
                  qx: qx,
                ),
                if (i < visibleEvents.length - 1) const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _DetailsStatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final QuanXColors qx;

  const _DetailsStatTile({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.qx,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: qx.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: qx.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: qx.textTertiary),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFamily: FontFamily.jetBrainsMono.value,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final QuanXColors qx;
  final VoidCallback onTap;

  const _DetailsTabPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.qx,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.14)
                : qx.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.35) : qx.separator,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? color : qx.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _CodeBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          fontFamily: FontFamily.jetBrainsMono.value,
          color: color,
        ),
      ),
    );
  }
}

class _DetailsEventCard extends StatelessWidget {
  final AppFlowEventRecord event;
  final String? explanation;
  final QuanXColors qx;

  const _DetailsEventCard({
    required this.event,
    required this.explanation,
    required this.qx,
  });

  @override
  Widget build(BuildContext context) {
    final accent = event.isIssue
        ? (event.level == 'error' ? qx.danger : qx.warning)
        : event.isEnrolledChild
        ? qx.success
        : qx.info;
    final image = event.image;
    final pid = event.pid;
    final reason = event.reason;
    final mode = event.mode;
    final win32 = event.win32Error;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: qx.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: event.isIssue
              ? accent.withValues(alpha: 0.28)
              : qx.separator,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              if (image != null)
                Text(
                  image,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: FontFamily.jetBrainsMono.value,
                    color: qx.textPrimary,
                  ),
                ),
              if (pid != null)
                _CodeBadge(text: 'PID $pid', color: qx.textSecondary),
              if (reason != null) _CodeBadge(text: reason, color: accent),
              if (mode != null) _CodeBadge(text: mode, color: accent),
              if (win32 != null)
                _CodeBadge(text: 'Win32 $win32', color: qx.textTertiary),
            ],
          ),
          if (explanation != null) ...[
            const SizedBox(height: 6),
            Text(
              explanation!,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: qx.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 6),
          SelectionArea(
            child: Text(
              event.message,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                fontFamily: FontFamily.jetBrainsMono.value,
                color: qx.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
