import 'dart:io';
import 'dart:ui' as ui;

import 'package:quanclash/common/common.dart';
import 'package:quanclash/common/log_filter.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/state.dart';
import 'package:quanclash/views/dashboard/widgets/dashboard_style.dart';
import 'package:quanclash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LogsView extends ConsumerStatefulWidget {
  const LogsView({super.key});

  @override
  ConsumerState<LogsView> createState() => _LogsViewState();
}

class _LogsViewState extends ConsumerState<LogsView> {
  final _logsStateNotifier = ValueNotifier<LogsState>(const LogsState());
  late ScrollController _scrollController;

  List<Log> _logs = [];

  @override
  void initState() {
    super.initState();
    _logs = ref.read(logsProvider).list;
    // Start at the newest entry, but never seed the position with an infinite
    // offset: `double.maxFinite` makes the viewport's scroll math overflow to
    // Infinity and crashes layout with "Infinity or NaN toInt". Jump once the
    // real extent is known instead.
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final end = _scrollController.position.maxScrollExtent;
      if (end.isFinite) {
        _scrollController.jumpTo(end);
      }
    });
    _logsStateNotifier.value = _logsStateNotifier.value.copyWith(logs: _logs);
    ref.listenManual(logsProvider.select((state) => VM(state.list)), (
      prev,
      next,
    ) {
      if (prev != next) {
        final isEquality = logListEquality.equals(prev?.a, next.a);
        if (!isEquality) {
          _logs = next.a;
          updateLogsThrottler();
        }
      }
    });
  }

  void _onSearch(String value) {
    _logsStateNotifier.value = _logsStateNotifier.value.copyWith(query: value);
  }

  @override
  void dispose() {
    _logsStateNotifier.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleExport(List<Log> visibleLogs, bool isFiltered) async {
    final appLocalizations = context.appLocalizations;
    final res = await globalState.safeRun<bool>(() async {
      if (!isFiltered) {
        return globalState.container.read(logsProvider.notifier).exportLogs();
      }
      final logString = await encodeLogsTask(visibleLogs);
      final tempFilePath = await appPath.tempFilePath;
      final file = File(tempFilePath);
      await file.safeWriteAsString(logString);
      return await picker.saveFileWithPath(utils.logFile, tempFilePath) != null;
    }, title: appLocalizations.exportLogs);
    if (res != true) return;
    globalState.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(text: appLocalizations.exportSuccess),
    );
  }

  void _toggleAutoScroll() {
    _logsStateNotifier.value = _logsStateNotifier.value.copyWith(
      autoScrollToEnd: !_logsStateNotifier.value.autoScrollToEnd,
    );
  }

  void updateLogsThrottler() {
    throttler.call(FunctionTag.logs, () {
      if (!mounted) {
        return;
      }
      final isEquality = logListEquality.equals(
        _logs,
        _logsStateNotifier.value.logs,
      );
      if (isEquality) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _logsStateNotifier.value = _logsStateNotifier.value.copyWith(
            logs: _logs,
          );
        }
      });
    }, duration: commonDuration);
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final surface = DashboardPalette.surface(context);
    final quanX = context.quanX;
    final filter = ref.watch(logFilterProvider);
    final filterNotifier = ref.read(logFilterProvider.notifier);
    final configuredApps = ref.watch(appFlowAppsProvider);
    return CommonScaffold(
      hideAppBar: true,
      hideTitle: true,
      title: appLocalizations.logs,
      backgroundColor: surface,
      body: ValueListenableBuilder<LogsState>(
        valueListenable: _logsStateNotifier,
        builder: (context, state, _) {
          final categoryCounts = countLogCategories(state.logs);
          final appFlowApps = collectAppFlowAppNames(
            logs: state.logs,
            configuredAppNames: configuredApps.map((app) => app.name),
          );
          final appFlowAppCounts = countAppFlowApps(state.logs);
          final filteredLogs = filterLogs(
            logs: state.logs,
            filter: filter,
            query: state.query,
          );
          final isFiltered =
              filter.hasActiveFilter || state.query.trim().isNotEmpty;
          return Column(
            children: [
              PageSearchToolbar(
                query: state.query,
                onQueryChanged: _onSearch,
                actions: [
                  IconButton(
                    tooltip: appLocalizations.exportLogs,
                    onPressed: () => _handleExport(filteredLogs, isFiltered),
                    icon: const Icon(QuanXIcons.save),
                  ),
                  IconButton(
                    tooltip: appLocalizations.autoScroll,
                    onPressed: _toggleAutoScroll,
                    icon: Icon(
                      state.autoScrollToEnd
                          ? QuanXIcons.ban
                          : QuanXIcons.arrowUpToLine,
                    ),
                  ),
                ],
              ),
              _LogFilterBar(
                filter: filter,
                categoryCounts: categoryCounts,
                appFlowApps: appFlowApps,
                appFlowAppCounts: appFlowAppCounts,
                onSelectCategory: filterNotifier.setCategory,
                onSelectAppFlowApp: filterNotifier.setAppFlowApp,
                onSelectLevel: filterNotifier.setLevel,
              ),
              Divider(height: 1, color: quanX.separator),
              Expanded(
                child: LogList(
                  items: filteredLogs,
                  controller: _scrollController,
                  reverse: true,
                  autoScrollToEnd: state.autoScrollToEnd,
                  onCancelAutoScroll: () {
                    _logsStateNotifier.value = _logsStateNotifier.value
                        .copyWith(autoScrollToEnd: false);
                  },
                  emptyLabel: appLocalizations.nullTip(appLocalizations.logs),
                  emptyIllustration: const LogEmptyIllustration(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LogFilterBar extends StatelessWidget {
  final LogFilterState filter;
  final Map<LogCategory, int> categoryCounts;
  final List<String> appFlowApps;
  final Map<String, int> appFlowAppCounts;
  final ValueChanged<LogCategory> onSelectCategory;
  final ValueChanged<String?> onSelectAppFlowApp;
  final ValueChanged<LogLevel?> onSelectLevel;

  const _LogFilterBar({
    required this.filter,
    required this.categoryCounts,
    required this.appFlowApps,
    required this.appFlowAppCounts,
    required this.onSelectCategory,
    required this.onSelectAppFlowApp,
    required this.onSelectLevel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final quanX = context.quanX;
    final showAppFlowApps = filter.category == LogCategory.appFlow;
    final totalAppFlowCount = categoryCounts[LogCategory.appFlow] ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _LogFilterChip(
                  key: const Key('log_tag_all'),
                  label: l10n.logTagAll,
                  count: categoryCounts[LogCategory.all] ?? 0,
                  selected: filter.category == LogCategory.all,
                  accent: DashboardPalette.accent(context),
                  onTap: () => onSelectCategory(LogCategory.all),
                ),
                const SizedBox(width: 6),
                _LogFilterChip(
                  key: const Key('log_tag_appflow'),
                  icon: QuanXIcons.split,
                  label: l10n.logTagAppFlow,
                  count: totalAppFlowCount,
                  selected: filter.category == LogCategory.appFlow,
                  accent: DashboardPalette.accent(context),
                  onTap: () => onSelectCategory(LogCategory.appFlow),
                ),
                const SizedBox(width: 6),
                _LogFilterChip(
                  key: const Key('log_tag_core'),
                  icon: QuanXIcons.cpu,
                  label: l10n.logTagCore,
                  count: categoryCounts[LogCategory.core] ?? 0,
                  selected: filter.category == LogCategory.core,
                  accent: DashboardPalette.blue,
                  onTap: () => onSelectCategory(LogCategory.core),
                ),
                const SizedBox(width: 6),
                _LogFilterChip(
                  key: const Key('log_tag_app'),
                  icon: QuanXIcons.monitor,
                  label: l10n.logTagApp,
                  count: categoryCounts[LogCategory.app] ?? 0,
                  selected: filter.category == LogCategory.app,
                  accent: quanX.textSecondary,
                  onTap: () => onSelectCategory(LogCategory.app),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Container(
                    width: 1,
                    height: 16,
                    color: quanX.separator,
                  ),
                ),
                _LogFilterChip(
                  key: const Key('log_level_all'),
                  label: l10n.logFilterAllLevels,
                  selected: filter.level == null,
                  accent: quanX.textSecondary,
                  compact: true,
                  onTap: () => onSelectLevel(null),
                ),
                const SizedBox(width: 6),
                for (final level in const [
                  LogLevel.info,
                  LogLevel.warning,
                  LogLevel.error,
                ]) ...[
                  _LogFilterChip(
                    key: Key('log_level_${level.name}'),
                    label: level.name,
                    selected: filter.level == level,
                    accent: _levelColor(context, level),
                    compact: true,
                    onTap: () => onSelectLevel(level),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (showAppFlowApps) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _LogFilterChip(
                    key: const Key('log_appflow_app_all'),
                    label: l10n.logFilterAllApps,
                    count: totalAppFlowCount,
                    selected: filter.appFlowApp == null,
                    accent: DashboardPalette.accent(context),
                    compact: true,
                    onTap: () => onSelectAppFlowApp(null),
                  ),
                  for (final appName in appFlowApps) ...[
                    const SizedBox(width: 6),
                    _LogFilterChip(
                      key: Key('log_appflow_app_$appName'),
                      label: appName,
                      count: appFlowAppCounts[appName.toLowerCase()] ?? 0,
                      selected:
                          filter.appFlowApp?.toLowerCase() ==
                          appName.toLowerCase(),
                      accent: DashboardPalette.accent(context),
                      compact: true,
                      onTap: () => onSelectAppFlowApp(appName),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LogFilterChip extends StatelessWidget {
  final IconData? icon;
  final String label;
  final int? count;
  final bool selected;
  final Color accent;
  final bool compact;
  final VoidCallback onTap;

  const _LogFilterChip({
    super.key,
    this.icon,
    required this.label,
    this.count,
    required this.selected,
    required this.accent,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final quanX = context.quanX;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 9 : 10,
            vertical: compact ? 4 : 5,
          ),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.14)
                : quanX.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.36)
                  : quanX.separator,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: compact ? 11.5 : 12.5,
                  color: selected ? accent : quanX.textTertiary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 11 : 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? accent : quanX.textSecondary,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'JetBrainsMono',
                    color: selected
                        ? accent.withValues(alpha: 0.85)
                        : quanX.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 全宽日志列表，行样式与连接/请求页一致。
class LogList extends StatefulWidget {
  final List<Log> items;
  final String emptyLabel;
  final Widget? emptyIllustration;
  final ScrollController? controller;
  final bool reverse;
  final bool autoScrollToEnd;
  final VoidCallback? onCancelAutoScroll;

  const LogList({
    super.key,
    required this.items,
    required this.emptyLabel,
    this.emptyIllustration,
    this.controller,
    this.reverse = false,
    this.autoScrollToEnd = true,
    this.onCancelAutoScroll,
  });

  @override
  State<LogList> createState() => _LogListState();
}

class _LogListState extends State<LogList> {
  late final ScrollController _listController;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _listController = widget.controller ?? ScrollController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _listController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return widget.emptyIllustration == null
          ? NullStatus(label: widget.emptyLabel)
          : NullStatus(
              label: widget.emptyLabel,
              illustration: widget.emptyIllustration!,
            );
    }
    Widget list = ListView.builder(
      controller: _listController,
      reverse: widget.reverse,
      itemExtent: 48,
      padding: EdgeInsets.zero,
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final log = widget.items[index];
        return LogRow(
          key: ValueKey('${log.dateTime}-$index'),
          log: log,
          onTap: () => showLogDetail(context, log),
        );
      },
    );
    if (widget.reverse) {
      list = ScrollToEndBox<Log>(
        controller: _listController,
        dataSource: widget.items,
        enable: widget.autoScrollToEnd,
        onCancelToEnd: widget.onCancelAutoScroll,
        child: list,
      );
    }
    return CommonScrollBar(controller: _listController, child: list);
  }
}

class LogRow extends StatefulWidget {
  final Log log;
  final VoidCallback onTap;

  const LogRow({super.key, required this.log, required this.onTap});

  @override
  State<LogRow> createState() => _LogRowState();
}

class _LogRowState extends State<LogRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = DashboardPalette.accent(context);
    final hoverColor = accent.withValues(alpha: isDark ? 0.16 : 0.08);
    final levelColor = _levelColor(context, log.logLevel);
    final payloadColor = log.logLevel.color(context) ?? quanX.textPrimary;
    final appFlowApp = extractAppFlowAppName(log.payload);
    final displayPayload = appFlowApp != null
        ? stripAppFlowLogPrefix(log.payload)
        : log.payload;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _hovered ? hoverColor : Colors.transparent,
              border: Border(bottom: BorderSide(color: quanX.separator)),
            ),
            child: Row(
              children: [
                _LevelPill(label: log.logLevel.name, color: levelColor),
                if (appFlowApp != null) ...[
                  const SizedBox(width: 8),
                  _AppTagPill(label: appFlowApp),
                ],
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayPayload,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: payloadColor,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  log.dateTime,
                  style: context.textTheme.labelSmall?.copyWith(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 10,
                    color: quanX.textTertiary,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    tooltip: context.appLocalizations.copy,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _logText(log)),
                      );
                      if (context.mounted) {
                        context.showNotifier(
                          context.appLocalizations.copySuccess,
                        );
                      }
                    },
                    icon: const Icon(QuanXIcons.copy),
                    iconSize: 15,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    color: quanX.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppTagPill extends StatelessWidget {
  final String label;

  const _AppTagPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final accent = DashboardPalette.accent(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            QuanXIcons.split,
            size: 10,
            color: accent,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  final String label;
  final Color color;

  const _LevelPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.textTheme.labelSmall?.copyWith(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

Color _levelColor(BuildContext context, LogLevel level) {
  final quanX = context.quanX;
  return switch (level) {
    LogLevel.info => DashboardPalette.blue,
    LogLevel.warning => DashboardPalette.orange,
    LogLevel.error => quanX.danger,
    LogLevel.debug || LogLevel.silent => quanX.textTertiary,
  };
}

String _logText(Log log) {
  return '${log.dateTime} [${log.logLevel.name}] ${log.payload}';
}

Future<void> showLogDetail(BuildContext context, Log log) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: log.logLevel.name,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) {
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.06),
                ),
              ),
            ),
          ),
          Center(child: _LogDetailModal(log: log)),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _LogDetailModal extends StatelessWidget {
  final Log log;

  const _LogDetailModal({required this.log});

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final quanX = context.quanX;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final surface = DashboardPalette.surface(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final levelColor = _levelColor(context, log.logLevel);
    final payloadColor = log.logLevel.color(context) ?? quanX.textPrimary;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
              blurRadius: 40,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: DashboardPalette.accent(
                        context,
                      ).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      log.logLevel.name.toUpperCase(),
                      style: context.textTheme.labelSmall?.copyWith(
                        color: DashboardPalette.accent(context),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(QuanXIcons.x),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Row(
                children: [
                  Icon(
                    QuanXIcons.clock,
                    size: 13,
                    color: quanX.textTertiary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    log.dateTime,
                    style: context.textTheme.labelSmall?.copyWith(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10.5,
                      color: quanX.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: levelColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: quanX.separator),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: SelectionArea(
                  child: Text(
                    log.payload,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: payloadColor,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: quanX.separator),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: _logText(log)),
                    );
                    if (context.mounted) {
                      context.showNotifier(l10n.copySuccess);
                    }
                  },
                  icon: const Icon(QuanXIcons.copy, size: 15),
                  label: Text(l10n.copyInfo),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: quanX.textSecondary,
                    side: BorderSide(color: quanX.separator),
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
