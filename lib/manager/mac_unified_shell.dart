import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/models/models.dart';
import 'package:quanclash/providers/providers.dart';
import 'package:quanclash/views/command_palette/command_palette.dart';
import 'package:quanclash/widgets/text.dart';
import 'package:window_ext/window_ext.dart';
import 'package:window_manager/window_manager.dart';

import 'window_manager.dart';

const double _macSidebarExpandedWidth = 224;
const double _macSidebarCompactWidth = 68;
const double _macToolbarHeight = 56;

/// Native macOS Sequoia/Tahoe unified split-view shell:
/// - Persistent translucent `.sidebar` with inset traffic lights (52pt header)
/// - Continuous draggable 52pt unified top toolbar with Live Status Pill & ⌘K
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
  bool _userCollapsed = false;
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
      _userCollapsed = !_userCollapsed;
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
        showMacCommandPalette(context);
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
            final bool compact = !hideSidebar && (_userCollapsed || maxWidth < 820);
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
                final reduced = MacWindowVisualState.reduceTransparency.value;
                final railMargin = MacWindowVisualState.railMargin;
                final railRadius = MacWindowVisualState.concentricRailRadius;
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
                          blurSigma: 28,
                          shadow: true,
                          enableHoverSheen: true,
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
                          // Scrollable page content glides smoothly beneath the
                          // floating Liquid Glass toolbar via Scroll Edge Effect.
                          Positioned.fill(
                            child: Padding(
                              padding: EdgeInsets.only(
                                top: _macToolbarHeight + railMargin - 8,
                              ),
                              child: MacScrollEdgeEffect(
                                topFadeHeight: 24,
                                enabled: !reduced,
                                child: ClipRect(child: widget.child),
                              ),
                            ),
                          ),
                          // Floating Liquid Glass Top Toolbar (Shared BackdropGroup)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: _MacUnifiedToolbar(
                              title: pageTitle,
                              leadingTrafficLightInset: hideSidebar,
                              railMargin: railMargin,
                              onToggleSidebar: _toggleSidebar,
                              onOpenPalette: () =>
                                  showMacCommandPalette(context),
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
      PageLabel.appFlow ||
      PageLabel.profiles => l10n.sectionMain,
      PageLabel.settings || PageLabel.tools => l10n.sectionSystem,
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 44pt header inside floating Side Rail: left reserved for centered traffic lights.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => windowManager.startDragging(),
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: compact
                        ? const SizedBox.shrink()
                        : _ToolbarGlassIconButton(
                            symbol: MacSFSymbols.sidebar,
                            fallback: Icons.view_sidebar_outlined,
                            tooltip: '折叠侧边栏 (⌃⌘S)',
                            onPressed: onToggleCollapse,
                          ),
                  ),
                ),
              ),
            ),
            // Brand lockup beneath traffic lights.
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 14 : 16,
                2,
                compact ? 14 : 16,
                12,
              ),
              child: Row(
                mainAxisAlignment: compact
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
                  if (!compact) ...[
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
                  horizontal: compact ? 8 : 10,
                  vertical: 2,
                ),
                children: _buildNavWidgets(context, isKeyWindow),
              ),
            ),
            // Bottom mini live status pill.
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 8 : 10,
                6,
                compact ? 8 : 10,
                12,
              ),
              child: compact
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
                        borderRadius: BorderRadius.circular(MacGlassRadii.nav),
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
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const Spacer(),
                          Text(
                            '↑${lastTraffic.up.traffic.show} ↓${lastTraffic.down.traffic.show}',
                            style: macMonoStyle(
                              Theme.of(context).textTheme.labelSmall,
                              fontSize: 10,
                              color: context.quanX.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildNavWidgets(BuildContext context, bool isKeyWindow) {
    final children = <Widget>[];
    String? currentSection;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (!compact) {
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
          compact: compact,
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

class _MacUnifiedToolbar extends ConsumerWidget {
  const _MacUnifiedToolbar({
    required this.title,
    required this.leadingTrafficLightInset,
    required this.railMargin,
    required this.onToggleSidebar,
    required this.onOpenPalette,
    required this.onJumpToProxies,
  });

  final String title;
  final bool leadingTrafficLightInset;
  final double railMargin;
  final VoidCallback onToggleSidebar;
  final VoidCallback onOpenPalette;
  final VoidCallback onJumpToProxies;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        : (isConnected
              ? context.appLocalizations.connected
              : context.appLocalizations.disconnected);

    final toolbarBackdropKey = BackdropKey();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: () async {
        if (await windowManager.isMaximized()) {
          await windowManager.unmaximize();
        } else {
          await windowManager.maximize();
        }
      },
      child: BackdropGroup(
        backdropKey: toolbarBackdropKey,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            leadingTrafficLightInset ? 82 : 16,
            railMargin,
            16,
            6,
          ),
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                if (leadingTrafficLightInset) ...[
                  _ToolbarGlassIconButton(
                    symbol: MacSFSymbols.sidebar,
                    fallback: Icons.view_sidebar_outlined,
                    tooltip: '展开侧边栏 (⌃⌘S)',
                    onPressed: onToggleSidebar,
                  ),
                  const SizedBox(width: 8),
                ],
                // Left floating Liquid Glass Title Pill
                MacGlassSurface(
                  radius: MacGlassRadii.pill,
                  blur: true,
                  blurSigma: 24,
                  backdropKey: toolbarBackdropKey,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const Spacer(),
                // Center floating Liquid Glass Mode Capsule (Rule / Global / Direct)
                MacGlassSurface(
                  radius: MacGlassRadii.pill,
                  blur: true,
                  blurSigma: 24,
                  backdropKey: toolbarBackdropKey,
                  shadow: false,
                  padding: const EdgeInsets.all(2),
                  child: SizedBox(
                    width: 186,
                    child: MacGlassSegmentedControl<Mode>(
                      items: Mode.values,
                      selected: mode,
                      height: 32,
                      pillShape: true,
                      labelBuilder: (item) => Intl.message(item.name),
                      onSelected: (next) {
                        ref
                            .read(setupActionProvider.notifier)
                            .changeMode(next);
                      },
                    ),
                  ),
                ),
                const Spacer(),
                // Right Shared-Backdrop Liquid Glass Control Group: Live Node + ⌘K
                MacGlassSurface(
                  radius: MacGlassRadii.pill,
                  blur: true,
                  blurSigma: 24,
                  backdropKey: toolbarBackdropKey,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onJumpToProxies,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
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
                                const SizedBox(width: 7),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 180,
                                  ),
                                  child: EmojiText(
                                    statusSummary,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: macMonoStyle(
                                      Theme.of(context).textTheme.labelSmall,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: context.quanX.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: 0.75,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        color: MacGlassTokens.of(context).hairlineBorder,
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onOpenPalette,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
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
                                    Theme.of(context).textTheme.labelSmall,
                                    fontSize: 11,
                                    color: context.quanX.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _ToolbarGlassIconButton extends StatefulWidget {
  const _ToolbarGlassIconButton({
    required this.symbol,
    required this.fallback,
    required this.tooltip,
    required this.onPressed,
  });

  final String symbol;
  final IconData fallback;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  State<_ToolbarGlassIconButton> createState() =>
      _ToolbarGlassIconButtonState();
}

class _ToolbarGlassIconButtonState extends State<_ToolbarGlassIconButton> {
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
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              color: _hovered
                  ? (tokens.isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.black.withValues(alpha: 0.06))
                  : Colors.transparent,
            ),
            child: Center(
              child: MacIcon(
                widget.symbol,
                fallback: widget.fallback,
                size: 15,
                color: _hovered
                    ? context.quanX.textPrimary
                    : context.quanX.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
