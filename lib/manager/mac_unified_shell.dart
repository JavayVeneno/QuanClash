import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/views/command_palette/command_palette.dart';
import 'package:quanclash/widgets/popup.dart';
import 'package:quanclash/widgets/text.dart';
import 'package:window_ext/window_ext.dart';
import 'package:window_manager/window_manager.dart';

import 'window_manager.dart';

const double _macSidebarExpandedWidth = 224;
const double _macSidebarCompactWidth = 92;
const double _macToolbarRowHeight = 40;
const double _macToolbarBottomPadding = 6;

/// Native macOS Sequoia/Tahoe unified split-view shell:
/// - Floating concentric translucent sidebar with inset traffic lights
/// - Clean draggable unified top toolbar with bare page title, Live Status Pill & ⌘K
/// - Automatic inactive-window desaturation & native `setSidebarWidth` sync
/// - Global macOS shortcuts (`⌘1`–`⌘7`, `⌘,`, `⌘K`, `⌃⌘S`, `⇧⌘T`, `⇧⌘P`)
class MacUnifiedShell extends ConsumerStatefulWidget {
  const MacUnifiedShell({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.child,
  });

  final List<NavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Widget child;

  @override
  ConsumerState<MacUnifiedShell> createState() => _MacUnifiedShellState();
}

class _MacUnifiedShellState extends ConsumerState<MacUnifiedShell> {
  bool? _manualCompact;
  bool _lastAutoCompact = false;
  double _lastSyncedWidth = -1;

  void _syncNativeSidebarWidth(double width) {
    if ((width - _lastSyncedWidth).abs() < 0.5) return;
    _lastSyncedWidth = width;
    windowExtManager.setSidebarWidth(width);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(sideWidthProvider) != width) {
        ref.read(sideWidthProvider.notifier).value = width;
      }
    });
  }

  void _toggleSidebar() {
    setState(() {
      final effectiveCompact = _manualCompact ?? _lastAutoCompact;
      _manualCompact = !effectiveCompact;
    });
  }

  void _selectByLabel(PageLabel label) {
    final idx = widget.items.indexWhere((item) => item.label == label);
    if (idx >= 0) {
      widget.onSelected(idx);
    }
  }

  Map<ShortcutActivator, VoidCallback> _buildShortcuts(BuildContext context) {
    final map = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () {
        showMacCommandPalette(context, onToggleSidebar: _toggleSidebar);
      },
      const SingleActivator(LogicalKeyboardKey.comma, meta: true): () {
        _selectByLabel(PageLabel.settings);
      },
      const SingleActivator(
        LogicalKeyboardKey.keyS,
        meta: true,
        control: true,
      ): _toggleSidebar,
      const SingleActivator(
        LogicalKeyboardKey.keyT,
        meta: true,
        shift: true,
      ): () {
        ref.read(systemActionProvider.notifier).updateTun();
      },
      const SingleActivator(
        LogicalKeyboardKey.keyP,
        meta: true,
        shift: true,
      ): () {
        ref.read(systemActionProvider.notifier).updateSystemProxy();
      },
    };

    const digitKeys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
    ];
    for (var i = 0; i < digitKeys.length && i < widget.items.length; i++) {
      final targetIndex = i;
      map[SingleActivator(digitKeys[i], meta: true)] = () {
        widget.onSelected(targetIndex);
      };
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: _buildShortcuts(context),
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final bool hideSidebar = maxWidth < 660;
            final bool autoCompact = maxWidth < 820;
            _lastAutoCompact = autoCompact;
            final bool compact = !hideSidebar && (_manualCompact ?? autoCompact);
            final double sidebarWidth = hideSidebar
                ? 0
                : (compact ? _macSidebarCompactWidth : _macSidebarExpandedWidth);

            _syncNativeSidebarWidth(sidebarWidth);

            final currentItem =
                widget.currentIndex >= 0 &&
                    widget.currentIndex < widget.items.length
                ? widget.items[widget.currentIndex]
                : null;
            final pageTitle = currentItem == null
                ? appName
                : Intl.message(currentItem.label.name);

            return ListenableBuilder(
              listenable: Listenable.merge([
                MacWindowVisualState.reduceTransparency,
                MacWindowVisualState.windowCornerRadius,
                MacWindowVisualState.osMajorVersion,
              ]),
              builder: (context, _) {
                final railMargin = MacWindowVisualState.railMargin;
                final railRadius = MacWindowVisualState.concentricRailRadius;
                final tokens = MacGlassTokens.of(context);
                final toolbarHeight =
                    railMargin + _macToolbarRowHeight + _macToolbarBottomPadding;
                return Row(
                  children: [
                    if (!hideSidebar)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: sidebarWidth,
                        padding: EdgeInsets.fromLTRB(
                          railMargin,
                          railMargin,
                          0,
                          railMargin,
                        ),
                        child: MacGlassSurface(
                          radius: railRadius,
                          blur: true,
                          blurSigma: 20,
                          shadow: true,
                          enableHoverSheen: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              tokens.sidebarWash,
                              Color.lerp(
                                tokens.sidebarWash,
                                tokens.isDark
                                    ? const Color(0xFF0A0C12)
                                    : const Color(0xFFEEF1F8),
                                tokens.isDark ? 0.20 : 0.25,
                              )!,
                            ],
                          ),
                          child: _MacSidebar(
                            items: widget.items,
                            currentIndex: widget.currentIndex,
                            compact: compact,
                            onSelected: widget.onSelected,
                            onToggleCollapse: _toggleSidebar,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: EdgeInsets.only(top: toolbarHeight),
                              child: ClipRect(child: widget.child),
                            ),
                          ),
                          // Unified Top Toolbar (Shared BackdropGroup)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: _MacUnifiedToolbar(
                              title: pageTitle,
                              leadingTrafficLightInset: hideSidebar,
                              showExpandSidebar: !hideSidebar && compact,
                              items: widget.items,
                              currentIndex: widget.currentIndex,
                              onSelected: widget.onSelected,
                              railMargin: railMargin,
                              onToggleSidebar: _toggleSidebar,
                              onOpenPalette: () => showMacCommandPalette(
                                context,
                                onToggleSidebar: _toggleSidebar,
                              ),
                              onJumpToProxies: () =>
                                  _selectByLabel(PageLabel.proxies),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _MacSidebar extends ConsumerWidget {
  const _MacSidebar({
    required this.items,
    required this.currentIndex,
    required this.compact,
    required this.onSelected,
    required this.onToggleCollapse,
  });

  final List<NavigationItem> items;
  final int currentIndex;
  final bool compact;
  final ValueChanged<int> onSelected;
  final VoidCallback onToggleCollapse;

  String _sectionOf(BuildContext context, PageLabel label) {
    final l10n = context.appLocalizations;
    return switch (label) {
      PageLabel.dashboard ||
      PageLabel.proxies ||
      PageLabel.profiles => l10n.sectionMain,
      PageLabel.appFlow ||
      PageLabel.settings ||
      PageLabel.tools => l10n.sectionSystem,
      _ => l10n.sectionMonitor,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = MacGlassTokens.of(context);
    final isStart = ref.watch(isStartProvider);
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final traffics = ref.watch(trafficsProvider).list;
    final lastTraffic = traffics.isNotEmpty ? traffics.last : const Traffic();

    return ValueListenableBuilder<bool>(
      valueListenable: MacWindowVisualState.isKeyWindow,
      builder: (context, isKeyWindow, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = compact || constraints.maxWidth < 168;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 40pt header inside floating Side Rail: shares exact horizontal axis
                // with native traffic lights and the right-hand unified toolbar.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => windowManager.startDragging(),
                  child: SizedBox(
                    height: _macToolbarRowHeight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: isCompact
                            ? const SizedBox.shrink()
                            : _ToolbarGlassIconButton(
                                symbol: MacSFSymbols.sidebar,
                                fallback: Icons.view_sidebar_outlined,
                                tooltip:
                                    context.appLocalizations.macSidebarCollapse,
                                onPressed: onToggleCollapse,
                              ),
                      ),
                    ),
                  ),
                ),
                // Brand lockup beneath traffic lights.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isCompact ? 14 : 16,
                    2,
                    isCompact ? 14 : 16,
                    12,
                  ),
                  child: Row(
                    mainAxisAlignment: isCompact
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.accent.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const ClipRRect(
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                          child: AppIcon(size: 30),
                        ),
                      ),
                      if (!isCompact) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                appName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      letterSpacing: -0.2,
                                    ),
                              ),
                              Text(
                                'mihomo · v$coreVersion',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: macMonoStyle(
                                  Theme.of(context).textTheme.labelSmall,
                                  fontSize: 10.5,
                                  color: context.quanX.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10,
                      vertical: 2,
                    ),
                    children: _buildNavWidgets(context, isKeyWindow, isCompact),
                  ),
                ),
                // Bottom mini live status pill with quick outbound mode switcher.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isCompact ? 8 : 10,
                    6,
                    isCompact ? 8 : 10,
                    12,
                  ),
                  child: CommonPopupBox(
                    targetBuilder: (open) {
                      final modeTrigger = isCompact
                          ? Center(
                              child: Tooltip(
                                message:
                                    '${Intl.message(mode.name)} · ↑${lastTraffic.up.traffic.show} ↓${lastTraffic.down.traffic.show}',
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: tokens.sunkenWell,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: tokens.hairlineBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                  child: Center(
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isStart
                                            ? const Color(0xFF34C759)
                                            : context.quanX.textTertiary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.sunkenWell,
                                borderRadius: BorderRadius.circular(
                                  MacGlassRadii.nav,
                                ),
                                border: Border.all(
                                  color: tokens.hairlineBorder,
                                  width: 0.75,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isStart
                                          ? const Color(0xFF34C759)
                                          : context.quanX.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    Intl.message(mode.name),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.unfold_more_rounded,
                                    size: 12,
                                    color: context.quanX.textTertiary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '↑${lastTraffic.up.traffic.show} ↓${lastTraffic.down.traffic.show}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: macMonoStyle(
                                        Theme.of(context).textTheme.labelSmall,
                                        fontSize: 10,
                                        color: context.quanX.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => open(offset: const Offset(0, -1)),
                          child: modeTrigger,
                        ),
                      );
                    },
                    popup: CommonPopupMenu(
                      minWidth: 150,
                      items: [
                        for (final targetMode in Mode.values)
                          PopupMenuItemData(
                            icon: targetMode == mode
                                ? QuanXIcons.check
                                : QuanXIcons.shuffle,
                            label: Intl.message(targetMode.name),
                            onPressed: () {
                              ref
                                  .read(setupActionProvider.notifier)
                                  .changeMode(targetMode);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _buildNavWidgets(
    BuildContext context,
    bool isKeyWindow,
    bool isCompact,
  ) {
    final children = <Widget>[];
    String? currentSection;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (!isCompact) {
        final section = _sectionOf(context, item.label);
        if (section != currentSection) {
          if (currentSection != null) {
            children.add(const SizedBox(height: 8));
          }
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
              child: Text(
                section,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: context.quanX.textTertiary.withValues(alpha: 0.78),
                ),
              ),
            ),
          );
          currentSection = section;
        }
      }

      final shortcut = item.label == PageLabel.settings
          ? '⌘,'
          : (i < 7 ? '⌘${i + 1}' : null);

      final sfSymbol = switch (item.label) {
        PageLabel.dashboard => MacSFSymbols.dashboard,
        PageLabel.proxies => MacSFSymbols.proxies,
        PageLabel.profiles => MacSFSymbols.profiles,
        PageLabel.appFlow => MacSFSymbols.appFlow,
        PageLabel.connections => MacSFSymbols.connections,
        PageLabel.requests => MacSFSymbols.requests,
        PageLabel.logs => MacSFSymbols.logs,
        PageLabel.settings => MacSFSymbols.settings,
        _ => null,
      };
      final Widget navIcon = sfSymbol != null && item.icon.icon != null
          ? MacIcon(sfSymbol, fallback: item.icon.icon!)
          : item.icon;

      children.add(
        _MacSidebarNavItem(
          icon: navIcon,
          label: Intl.message(item.label.name),
          shortcut: shortcut,
          selected: i == currentIndex,
          compact: isCompact,
          isKeyWindow: isKeyWindow,
          onTap: () => onSelected(i),
        ),
      );
    }
    return children;
  }
}

class _MacSidebarNavItem extends StatefulWidget {
  const _MacSidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.isKeyWindow,
    required this.onTap,
    this.shortcut,
  });

  final Widget icon;
  final String label;
  final String? shortcut;
  final bool selected;
  final bool compact;
  final bool isKeyWindow;
  final VoidCallback onTap;

  @override
  State<_MacSidebarNavItem> createState() => _MacSidebarNavItemState();
}

class _MacSidebarNavItemState extends State<_MacSidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final selectedBg = widget.isKeyWindow
        ? tokens.accent
        : (tokens.isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.10));
    final selectedFg = widget.isKeyWindow
        ? Colors.white
        : context.quanX.textPrimary;
    final hoverBg = tokens.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.045);

    final fg = widget.selected
        ? selectedFg
        : (_hovered ? context.quanX.textPrimary : context.quanX.textSecondary);

    Widget tile = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      height: 34,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(horizontal: widget.compact ? 0 : 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          MacWindowVisualState.concentricNavRadius,
        ),
        gradient: widget.selected && widget.isKeyWindow
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  selectedBg,
                  Color.lerp(selectedBg, const Color(0xFF8B7BFF), 0.25)!,
                ],
              )
            : null,
        color: widget.selected
            ? (widget.isKeyWindow ? null : selectedBg)
            : (_hovered ? hoverBg : Colors.transparent),
        boxShadow: widget.selected && widget.isKeyWindow
            ? [
                BoxShadow(
                  color: tokens.accent.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: widget.compact
          ? Center(
              child: IconTheme(
                data: IconThemeData(size: 17, color: fg),
                child: widget.icon,
              ),
            )
          : Row(
              children: [
                IconTheme(
                  data: IconThemeData(size: 16.5, color: fg),
                  child: widget.icon,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                if (widget.shortcut != null)
                  Text(
                    widget.shortcut!,
                    style: macMonoStyle(
                      Theme.of(context).textTheme.labelSmall,
                      fontSize: 10.5,
                      color: widget.selected
                          ? fg.withValues(alpha: 0.72)
                          : context.quanX.textTertiary.withValues(alpha: 0.70),
                    ),
                  ),
              ],
            ),
    );

    if (widget.compact) {
      tile = Tooltip(message: widget.label, child: tile);
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: tile,
      ),
    );
  }
}

class _MacUnifiedToolbar extends ConsumerStatefulWidget {
  const _MacUnifiedToolbar({
    required this.title,
    required this.leadingTrafficLightInset,
    required this.showExpandSidebar,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.railMargin,
    required this.onToggleSidebar,
    required this.onOpenPalette,
    required this.onJumpToProxies,
  });

  final String title;
  final bool leadingTrafficLightInset;
  final bool showExpandSidebar;
  final List<NavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final double railMargin;
  final VoidCallback onToggleSidebar;
  final VoidCallback onOpenPalette;
  final VoidCallback onJumpToProxies;

  @override
  ConsumerState<_MacUnifiedToolbar> createState() => _MacUnifiedToolbarState();
}

class _MacUnifiedToolbarState extends ConsumerState<_MacUnifiedToolbar> {
  bool _isPinned = false;

  @override
  void initState() {
    super.initState();
    _loadPinState();
  }

  Future<void> _loadPinState() async {
    try {
      final pinned = await windowManager.isAlwaysOnTop();
      if (mounted && pinned != _isPinned) {
        setState(() => _isPinned = pinned);
      }
    } catch (_) {
      // Ignore platform channel errors in headless widget tests.
    }
  }

  Future<void> _togglePin() async {
    final next = !_isPinned;
    setState(() => _isPinned = next);
    try {
      await windowManager.setAlwaysOnTop(next);
      final actual = await windowManager.isAlwaysOnTop();
      if (mounted && actual != _isPinned) {
        setState(() => _isPinned = actual);
      }
    } catch (_) {
      // Ignore platform channel errors in headless widget tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final coreStatus = ref.watch(coreStatusProvider);
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final currentProfile = ref.watch(currentProfileProvider);
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    final delayMap = ref.watch(delayDataSourceProvider);
    final defaultTestUrlVal = ref.watch(
      appSettingProvider.select((s) => s.testUrl),
    );

    final group = computeCurrentGroup(
      groups,
      preferredName: currentProfile?.currentGroupName,
      selectedMap: selectedMap,
      mode: mode,
    );
    final nodeName = group == null
        ? ''
        : computeRealSelectedProxyState(
            group.now ?? '',
            groups: groups,
            selectedMap: selectedMap,
          ).proxyName;
    final testUrl = group?.testUrl.takeFirstValid([defaultTestUrlVal]);
    final delay = nodeName.isEmpty ? null : delayMap[testUrl]?[nodeName];

    final isConnected = coreStatus == CoreStatus.connected;
    final dotColor = switch (coreStatus) {
      CoreStatus.connected => const Color(0xFF34C759),
      CoreStatus.connecting => const Color(0xFFFF9500),
      _ => context.quanX.textTertiary,
    };

    final statusSummary = isConnected && nodeName.isNotEmpty
        ? (delay != null && delay > 0 ? '$nodeName · ${delay}ms' : nodeName)
        : (isConnected ? l10n.connected : l10n.disconnected);

    return Stack(
      children: [
          // Keep window drag & titlebar double-tap behind interactive toolbar
          // buttons so button clicks fire immediately without 300ms double-tap lag.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => windowManager.startDragging(),
              onDoubleTap: () async {
                if (await windowManager.isMaximized()) {
                  await windowManager.unmaximize();
                } else {
                  await windowManager.maximize();
                }
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.leadingTrafficLightInset ? 88 : 18,
              widget.railMargin,
              16,
              _macToolbarBottomPadding,
            ),
            child: SizedBox(
              height: _macToolbarRowHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableWidth = constraints.maxWidth;
                  final statusMaxWidth = (availableWidth * 0.36).clamp(
                    72.0,
                    190.0,
                  );
                  final showStatusLabel = availableWidth >= 300;
                  return Row(
                    children: [
                      if (widget.leadingTrafficLightInset) ...[
                        CommonPopupBox(
                          targetBuilder: (open) {
                            return _ToolbarGlassIconButton(
                              symbol: MacSFSymbols.sidebar,
                              fallback: Icons.view_sidebar_outlined,
                              tooltip: l10n.macNavigationMenu,
                              onPressed: () => open(offset: const Offset(0, 10)),
                            );
                          },
                          popup: CommonPopupMenu(
                            minWidth: 180,
                            items: [
                              for (var i = 0; i < widget.items.length; i++)
                                PopupMenuItemData(
                                  icon: i == widget.currentIndex
                                      ? QuanXIcons.check
                                      : widget.items[i].icon.icon,
                                  label: Intl.message(
                                    widget.items[i].label.name,
                                  ),
                                  onPressed: () => widget.onSelected(i),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (widget.showExpandSidebar) ...[
                        _ToolbarGlassIconButton(
                          symbol: MacSFSymbols.sidebar,
                          fallback: Icons.view_sidebar_outlined,
                          tooltip: l10n.macSidebarExpand,
                          onPressed: widget.onToggleSidebar,
                        ),
                        const SizedBox(width: 8),
                      ],
                      // Clean native macOS bare page title (no glass pill around static text)
                      Expanded(
                        child: IgnorePointer(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.25,
                                  color: context.quanX.textPrimary,
                                ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ToolbarGlassIconButton(
                        symbol: _isPinned
                            ? MacSFSymbols.pinFill
                            : MacSFSymbols.pin,
                        fallback: QuanXIcons.pin,
                        tooltip: _isPinned
                            ? l10n.macUnpinWindow
                            : l10n.macPinWindow,
                        active: _isPinned,
                        onPressed: _togglePin,
                      ),
                      const SizedBox(width: 6),
                      // Right Liquid Glass Control Group with real-time refraction: Live Node + ⌘K
                      MacGlassSurface(
                        radius: MacGlassRadii.pill,
                        blur: true,
                        blurSigma: 16,
                        shadow: false,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ToolbarCapsuleSegment(
                              tooltip: l10n.macJumpToProxies,
                              onTap: widget.onJumpToProxies,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: dotColor,
                                      boxShadow: isConnected
                                          ? [
                                              BoxShadow(
                                                color: dotColor.withValues(
                                                  alpha: 0.55,
                                                ),
                                                blurRadius: 6,
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                                  if (showStatusLabel) ...[
                                    const SizedBox(width: 7),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: statusMaxWidth,
                                      ),
                                      child: EmojiText(
                                        statusSummary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: macMonoStyle(
                                          Theme.of(
                                            context,
                                          ).textTheme.labelSmall,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: context.quanX.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Container(
                              width: 0.75,
                              height: 16,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              color: MacGlassTokens.of(context).hairlineBorder,
                            ),
                            _ToolbarCapsuleSegment(
                              tooltip: l10n.macCommandPalette,
                              onTap: widget.onOpenPalette,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  MacIcon(
                                    MacSFSymbols.search,
                                    fallback: QuanXIcons.search,
                                    size: 13,
                                    color: context.quanX.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '⌘K',
                                    style: macMonoStyle(
                                      Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                      fontSize: 11,
                                      color: context.quanX.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      );
  }
}

class _ToolbarCapsuleSegment extends StatefulWidget {
  const _ToolbarCapsuleSegment({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_ToolbarCapsuleSegment> createState() => _ToolbarCapsuleSegmentState();
}

class _ToolbarCapsuleSegmentState extends State<_ToolbarCapsuleSegment> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(MacGlassRadii.pill),
              color: _hovered
                  ? (tokens.isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.06))
                  : Colors.transparent,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _ToolbarGlassIconButton extends StatefulWidget {
  const _ToolbarGlassIconButton({
    required this.symbol,
    required this.fallback,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final String symbol;
  final IconData fallback;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  State<_ToolbarGlassIconButton> createState() =>
      _ToolbarGlassIconButtonState();
}

class _ToolbarGlassIconButtonState extends State<_ToolbarGlassIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final bgColor = widget.active
        ? tokens.accent.withValues(alpha: tokens.isDark ? 0.24 : 0.14)
        : (_hovered
              ? (tokens.isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.black.withValues(alpha: 0.06))
              : Colors.transparent);
    final fgColor = widget.active
        ? tokens.accent
        : (_hovered ? context.quanX.textPrimary : context.quanX.textSecondary);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              color: bgColor,
            ),
            child: Center(
              child: MacIcon(
                widget.symbol,
                fallback: widget.fallback,
                size: 15,
                color: fgColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
