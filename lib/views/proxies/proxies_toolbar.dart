import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/widgets/widgets.dart';

import 'toolbar_icons.dart';

class _ToolbarTokens {
  const _ToolbarTokens({
    required this.isDark,
    required this.glassFill,
    required this.rimLeft,
    required this.rimTop,
    required this.rimMid,
    required this.rimWarm,
    required this.hover,
    required this.icon,
    required this.iconMuted,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.popoverFill,
    required this.divider,
    required this.shadowColor,
  });

  final bool isDark;
  final Color glassFill;
  final Color rimLeft;
  final Color rimTop;
  final Color rimMid;
  final Color rimWarm;
  final Color hover;
  final Color icon;
  final Color iconMuted;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color popoverFill;
  final Color divider;
  final Color shadowColor;

  factory _ToolbarTokens.of(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    if (isDark) {
      return const _ToolbarTokens(
        isDark: true,
        glassFill: Color.fromRGBO(52, 56, 68, 0.41),
        rimLeft: Color.fromRGBO(182, 224, 255, 0.86),
        rimTop: Color.fromRGBO(255, 255, 255, 0.26),
        rimMid: Color.fromRGBO(255, 255, 255, 0.09),
        rimWarm: Color.fromRGBO(255, 214, 178, 0.34),
        hover: Color.fromRGBO(255, 255, 255, 0.065),
        icon: Color(0xFFFFFFFF),
        iconMuted: Color.fromRGBO(255, 255, 255, 0.72),
        textPrimary: Color(0xFFF5F6FA),
        textSecondary: Color(0xFFA8B0C2),
        textMuted: Color(0xFF6D758A),
        popoverFill: Color.fromRGBO(40, 44, 56, 0.90),
        divider: Color.fromRGBO(255, 255, 255, 0.10),
        shadowColor: Color.fromRGBO(0, 0, 0, 0.42),
      );
    }
    return const _ToolbarTokens(
      isDark: false,
      glassFill: Color.fromRGBO(255, 255, 255, 0.54),
      rimLeft: Color.fromRGBO(255, 255, 255, 0.98),
      rimTop: Color.fromRGBO(255, 255, 255, 0.88),
      rimMid: Color.fromRGBO(22, 24, 34, 0.085),
      rimWarm: Color.fromRGBO(120, 140, 180, 0.28),
      hover: Color.fromRGBO(22, 24, 34, 0.045),
      icon: Color(0xFF151720),
      iconMuted: Color.fromRGBO(21, 23, 32, 0.68),
      textPrimary: Color(0xFF161821),
      textSecondary: Color(0xFF52586D),
      textMuted: Color(0xFF8389A0),
      popoverFill: Color.fromRGBO(255, 255, 255, 0.92),
      divider: Color.fromRGBO(22, 24, 34, 0.09),
      shadowColor: Color.fromRGBO(22, 26, 48, 0.12),
    );
  }
}

/// Flattened frosted-glass ribbon toolbar for the Proxies page.
class ProxiesGlassToolbar extends StatefulWidget {
  const ProxiesGlassToolbar({
    super.key,
    required this.isMobile,
    required this.showChainButton,
    required this.hasProviders,
    required this.viewMode,
    required this.proxiesType,
    required this.sortType,
    required this.sortAscending,
    required this.testingPurity,
    required this.purityCompleted,
    required this.purityTotal,
    required this.testingDelay,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onMobileSearchTap,
    required this.onLocate,
    required this.onToggleViewMode,
    required this.onToggleLayoutMode,
    required this.onSortLeftClick,
    required this.onSelectSortType,
    required this.onToggleSortDirection,
    required this.onOpenChains,
    required this.onBatchPurityTest,
    required this.onOpenProviders,
    required this.onDelayTest,
  });

  final bool isMobile;
  final bool showChainButton;
  final bool hasProviders;
  final ProxiesGroupMode viewMode;
  final ProxiesType proxiesType;
  final ProxiesSortType sortType;
  final bool sortAscending;
  final bool testingPurity;
  final int purityCompleted;
  final int purityTotal;
  final bool testingDelay;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onMobileSearchTap;
  final VoidCallback onLocate;
  final VoidCallback onToggleViewMode;
  final VoidCallback onToggleLayoutMode;
  final VoidCallback onSortLeftClick;
  final ValueChanged<ProxiesSortType> onSelectSortType;
  final VoidCallback onToggleSortDirection;
  final VoidCallback onOpenChains;
  final VoidCallback onBatchPurityTest;
  final VoidCallback onOpenProviders;
  final VoidCallback onDelayTest;

  @override
  State<ProxiesGlassToolbar> createState() => ProxiesGlassToolbarState();
}

class ProxiesGlassToolbarState extends State<ProxiesGlassToolbar> {
  final GlobalKey<_GlassSearchOrbState> _searchOrbKey = GlobalKey();

  /// Collapses and clears the inline desktop search orb when leaving the page.
  void collapseSearch() {
    _searchOrbKey.currentState?.clearAndCollapse();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final tokens = _ToolbarTokens.of(context);
    final isRegion = widget.viewMode == ProxiesGroupMode.region;
    final isCard = widget.proxiesType == ProxiesType.tab;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _GlassSearchOrb(
            key: _searchOrbKey,
            tokens: tokens,
            isMobile: widget.isMobile,
            query: widget.searchQuery,
            tooltip: l10n.search,
            onSearchChanged: widget.onSearchChanged,
            onMobileTap: widget.onMobileSearchTap,
          ),
          const SizedBox(width: 10),
          _GlassRibbonSurface(
            tokens: tokens,
            borderRadius: 19,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                _RibbonIconButton(
                  key: const ValueKey('proxies_toolbar_locate'),
                  tokens: tokens,
                  tooltip: l10n.proxiesLocateSelected,
                  onTap: widget.onLocate,
                  child: const ProxiesToolbarIcon(
                    ProxiesToolbarIconKind.locate,
                    size: 18,
                  ),
                ),
                _RibbonIconButton(
                  key: const ValueKey('proxies_toolbar_view_mode'),
                  tokens: tokens,
                  tooltip: isRegion
                      ? l10n.proxiesViewRegion
                      : l10n.proxiesViewAll,
                  isActive: !isRegion,
                  onTap: widget.onToggleViewMode,
                  child: _AnimatedIconSwap(
                    keyId: isRegion ? 'region' : 'all',
                    child: ProxiesToolbarIcon(
                      isRegion
                          ? ProxiesToolbarIconKind.region
                          : ProxiesToolbarIconKind.all,
                      size: 18,
                    ),
                  ),
                ),
                _RibbonIconButton(
                  key: const ValueKey('proxies_toolbar_layout_mode'),
                  tokens: tokens,
                  tooltip: isCard
                      ? l10n.proxiesLayoutCard
                      : l10n.proxiesLayoutList,
                  isActive: !isCard,
                  onTap: widget.onToggleLayoutMode,
                  child: _AnimatedIconSwap(
                    keyId: isCard ? 'card' : 'list',
                    child: ProxiesToolbarIcon(
                      isCard
                          ? ProxiesToolbarIconKind.card
                          : ProxiesToolbarIconKind.list,
                      size: 18,
                    ),
                  ),
                ),
                _SortRibbonButton(
                  key: const ValueKey('proxies_toolbar_sort'),
                  tokens: tokens,
                  sortType: widget.sortType,
                  sortAscending: widget.sortAscending,
                  onLeftClick: widget.onSortLeftClick,
                  onSelectSortType: widget.onSelectSortType,
                  onToggleDirection: widget.onToggleSortDirection,
                ),
                if (widget.showChainButton)
                  _RibbonIconButton(
                    key: const ValueKey('proxies_toolbar_chain'),
                    tokens: tokens,
                    tooltip: l10n.proxyChainTitle,
                    onTap: widget.onOpenChains,
                    child: const MobiusIcon(size: 18),
                  ),
                _RibbonIconButton(
                  key: const ValueKey('proxies_toolbar_purity'),
                  tokens: tokens,
                  tooltip: widget.testingPurity
                      ? l10n.proxiesBatchPurityProgress(
                          widget.purityCompleted,
                          widget.purityTotal,
                        )
                      : l10n.proxiesBatchPurityTest,
                  isActive: widget.testingPurity,
                  minWidth: widget.testingPurity ? 0 : 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onTap: widget.onBatchPurityTest,
                  child: _PurityButtonContent(
                    testing: widget.testingPurity,
                    completed: widget.purityCompleted,
                    total: widget.purityTotal,
                  ),
                ),
                if (widget.hasProviders)
                  _RibbonIconButton(
                    key: const ValueKey('proxies_toolbar_providers'),
                    tokens: tokens,
                    tooltip: l10n.providers,
                    onTap: widget.onOpenProviders,
                    child: const ProxiesToolbarIcon(
                      ProxiesToolbarIconKind.providers,
                      size: 18,
                    ),
                  ),
                _RibbonIconButton(
                  key: const ValueKey('proxies_toolbar_delay'),
                  tokens: tokens,
                  tooltip: widget.testingDelay
                      ? l10n.proxiesDelayTesting
                      : l10n.delayTest,
                  isActive: widget.testingDelay,
                  forcePrimaryContrast: true,
                  minWidth: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onTap: widget.onDelayTest,
                  child: widget.testingDelay
                      ? const ProxiesToolbarSpinner(size: 18)
                      : const ProxiesToolbarIcon(
                          ProxiesToolbarIconKind.bolt,
                          size: 18,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PurityButtonContent extends StatelessWidget {
  const _PurityButtonContent({
    required this.testing,
    required this.completed,
    required this.total,
  });

  final bool testing;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    if (!testing) {
      return const ProxiesToolbarIcon(
        ProxiesToolbarIconKind.quality,
        size: 18,
      );
    }
    final fg =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ProxiesToolbarSpinner(size: 16),
        if (total > 0) ...[
          const SizedBox(width: 4),
          Text(
            '$completed/$total',
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'JetBrainsMono',
              fontWeight: FontWeight.w500,
              color: fg.withValues(alpha: 0.92),
              height: 1.0,
            ),
          ),
        ],
      ],
    );
  }
}

class _GlassRibbonSurface extends StatelessWidget {
  const _GlassRibbonSurface({
    required this.tokens,
    required this.borderRadius,
    required this.height,
    required this.padding,
    required this.child,
  });

  final _ToolbarTokens tokens;
  final double borderRadius;
  final double height;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: tokens.shadowColor,
            blurRadius: tokens.isDark ? 18 : 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: CustomPaint(
            foregroundPainter: _DirectionalRimPainter(
              radius: borderRadius,
              strokeWidth: 1.0,
              colors: [
                tokens.rimLeft,
                tokens.rimTop,
                tokens.rimMid,
                tokens.rimWarm,
              ],
              stops: const [0.0, 0.18, 0.56, 1.0],
            ),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                color: tokens.glassFill,
                borderRadius: radius,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionalRimPainter extends CustomPainter {
  const _DirectionalRimPainter({
    required this.radius,
    required this.strokeWidth,
    required this.colors,
    required this.stops,
  });

  final double radius;
  final double strokeWidth;
  final List<Color> colors;
  final List<double> stops;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth * 0.5;
    final rect = Offset(inset, inset) &
        Size(size.width - strokeWidth, size.height - strokeWidth);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: const Alignment(-0.9, -0.55),
        end: const Alignment(0.95, 0.72),
        colors: colors,
        stops: stops,
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_DirectionalRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.colors != colors ||
        oldDelegate.stops != stops;
  }
}

class _RibbonIconButton extends StatefulWidget {
  const _RibbonIconButton({
    super.key,
    required this.tokens,
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.isActive = false,
    this.forcePrimaryContrast = false,
    this.minWidth = 44,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  final _ToolbarTokens tokens;
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final bool isActive;
  final bool forcePrimaryContrast;
  final double minWidth;
  final EdgeInsetsGeometry padding;

  @override
  State<_RibbonIconButton> createState() => _RibbonIconButtonState();
}

class _RibbonIconButtonState extends State<_RibbonIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final activeColor = tokens.isDark ? tokens.icon : const Color(0xFF101219);
    final fg = widget.isActive
        ? activeColor
        : (widget.forcePrimaryContrast || _hovered
              ? tokens.icon
              : tokens.iconMuted);

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 420),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 140),
            child: _RibbonHoverShell(
              tokens: tokens,
              hovered: _hovered,
              height: 32,
              minWidth: widget.minWidth,
              padding: widget.padding,
              child: IconTheme(
                data: IconThemeData(size: 18, color: fg),
                child: Center(widthFactor: 1, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Borderless hover highlight shell — zero inner boxes or outline rings.
class _RibbonHoverShell extends StatelessWidget {
  const _RibbonHoverShell({
    required this.tokens,
    required this.hovered,
    required this.height,
    required this.minWidth,
    required this.padding,
    required this.child,
  });

  final _ToolbarTokens tokens;
  final bool hovered;
  final double height;
  final double minWidth;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      height: height,
      constraints: BoxConstraints(minWidth: minWidth),
      padding: padding,
      decoration: BoxDecoration(
        color: hovered ? tokens.hover : Colors.transparent,
        borderRadius: BorderRadius.circular(height * 0.5),
      ),
      child: child,
    );
  }
}

class _AnimatedIconSwap extends StatelessWidget {
  const _AnimatedIconSwap({required this.keyId, required this.child});

  final String keyId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) {
        final scale = Tween<double>(begin: 0.76, end: 1.0).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
      child: KeyedSubtree(key: ValueKey(keyId), child: child),
    );
  }
}

class _SortRibbonButton extends StatefulWidget {
  const _SortRibbonButton({
    super.key,
    required this.tokens,
    required this.sortType,
    required this.sortAscending,
    required this.onLeftClick,
    required this.onSelectSortType,
    required this.onToggleDirection,
  });

  final _ToolbarTokens tokens;
  final ProxiesSortType sortType;
  final bool sortAscending;
  final VoidCallback onLeftClick;
  final ValueChanged<ProxiesSortType> onSelectSortType;
  final VoidCallback onToggleDirection;

  @override
  State<_SortRibbonButton> createState() => _SortRibbonButtonState();
}

class _SortRibbonButtonState extends State<_SortRibbonButton> {
  static const _toggleDirValue = '_toggle_dir_';

  bool _hovered = false;
  bool _pressed = false;
  bool _menuOpen = false;

  String _shortLabel(BuildContext context) {
    final l10n = context.appLocalizations;
    return switch (widget.sortType) {
      ProxiesSortType.none => '',
      ProxiesSortType.delay => l10n.delay,
      ProxiesSortType.name => l10n.name,
      ProxiesSortType.purity => l10n.proxiesSortPurityShort,
    };
  }

  Future<void> _openSortMenu() async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    if (box == null || overlay == null) {
      return;
    }
    final topLeft = box.localToGlobal(
      Offset(0, box.size.height + 8),
      ancestor: overlay,
    );
    final position = RelativeRect.fromLTRB(
      topLeft.dx,
      topLeft.dy,
      (overlay.size.width - topLeft.dx).clamp(0.0, overlay.size.width),
      (overlay.size.height - topLeft.dy).clamp(0.0, overlay.size.height),
    );
    final l10n = context.appLocalizations;
    final tokens = widget.tokens;

    setState(() => _menuOpen = true);
    final selected = await showMenu<Object>(
      context: context,
      useRootNavigator: true,
      position: position,
      color: tokens.popoverFill,
      elevation: 14,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tokens.divider),
      ),
      constraints: const BoxConstraints(minWidth: 184, maxWidth: 230),
      items: [
        PopupMenuItem<Object>(
          enabled: false,
          height: 30,
          child: Text(
            l10n.proxiesSortMenuTitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: tokens.textMuted,
            ),
          ),
        ),
        _buildSortOptionItem(
          value: ProxiesSortType.none,
          label: l10n.proxiesSortDefault,
        ),
        _buildSortOptionItem(
          value: ProxiesSortType.delay,
          label: l10n.proxiesSortByDelay,
        ),
        _buildSortOptionItem(
          value: ProxiesSortType.name,
          label: l10n.proxiesSortByName,
        ),
        _buildSortOptionItem(
          value: ProxiesSortType.purity,
          label: l10n.proxiesSortByPurity,
        ),
        const PopupMenuDivider(height: 9),
        PopupMenuItem<Object>(
          value: _toggleDirValue,
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.sortAscending
                      ? l10n.proxiesSortAsc
                      : l10n.proxiesSortDesc,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Text(
                widget.sortAscending ? '↑' : '↓',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (mounted) {
      setState(() => _menuOpen = false);
    }
    if (!mounted || selected == null) {
      return;
    }
    if (selected == _toggleDirValue) {
      widget.onToggleDirection();
      return;
    }
    if (selected is ProxiesSortType) {
      widget.onSelectSortType(selected);
    }
  }

  PopupMenuItem<Object> _buildSortOptionItem({
    required ProxiesSortType value,
    required String label,
  }) {
    final tokens = widget.tokens;
    final selected = widget.sortType == value;
    return PopupMenuItem<Object>(
      value: value,
      height: 36,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: tokens.textPrimary,
              ),
            ),
          ),
          if (selected)
            Icon(
              QuanXIcons.check,
              size: 14.5,
              color: tokens.textPrimary,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final tokens = widget.tokens;
    final isActive = widget.sortType != ProxiesSortType.none;
    final activeColor = tokens.isDark ? tokens.icon : const Color(0xFF101219);
    final fg = isActive
        ? activeColor
        : (_hovered || _menuOpen ? tokens.icon : tokens.iconMuted);
    final arrow = widget.sortAscending ? '↑' : '↓';

    return Tooltip(
      message: _menuOpen ? '' : l10n.proxiesSortTooltip,
      waitDuration: const Duration(milliseconds: 420),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onLeftClick,
          onSecondaryTapUp: (_) => _openSortMenu(),
          onLongPress: _openSortMenu,
          child: AnimatedScale(
            scale: _pressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 140),
            child: _RibbonHoverShell(
              tokens: tokens,
              hovered: _hovered || _menuOpen,
              height: 32,
              minWidth: isActive ? 0 : 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: IconTheme(
                data: IconThemeData(size: isActive ? 15 : 18, color: fg),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AnimatedIconSwap(
                      keyId:
                          '${widget.sortType.name}_${widget.sortAscending ? 'a' : 'd'}',
                      child: ProxiesToolbarIcon(
                        isActive
                            ? (widget.sortAscending
                                  ? ProxiesToolbarIconKind.sortBareAsc
                                  : ProxiesToolbarIconKind.sortBareDesc)
                            : (widget.sortAscending
                                  ? ProxiesToolbarIconKind.sortAsc
                                  : ProxiesToolbarIconKind.sortDesc),
                        size: isActive ? 15 : 18,
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 4),
                      Text(
                        '${_shortLabel(context)}$arrow',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: fg.withValues(alpha: 0.92),
                          height: 1.0,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassSearchOrb extends StatefulWidget {
  const _GlassSearchOrb({
    super.key,
    required this.tokens,
    required this.isMobile,
    required this.query,
    required this.tooltip,
    required this.onSearchChanged,
    required this.onMobileTap,
  });

  final _ToolbarTokens tokens;
  final bool isMobile;
  final String query;
  final String tooltip;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onMobileTap;

  @override
  State<_GlassSearchOrb> createState() => _GlassSearchOrbState();
}

class _GlassSearchOrbState extends State<_GlassSearchOrb> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _expanded = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.query;
    _expanded = !widget.isMobile && widget.query.isNotEmpty;
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant _GlassSearchOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
    if (widget.isMobile && _expanded) {
      _expanded = false;
      _focusNode.unfocus();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus && _expanded && _controller.text.isEmpty) {
      setState(() => _expanded = false);
    }
  }

  void _expand() {
    if (widget.isMobile) {
      widget.onMobileTap();
      return;
    }
    if (!_expanded) {
      setState(() => _expanded = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _expanded) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  void clearAndCollapse() {
    if (_controller.text.isNotEmpty) {
      _controller.clear();
      widget.onSearchChanged('');
    }
    if (_expanded) {
      setState(() => _expanded = false);
    }
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final showExpanded = !widget.isMobile && _expanded;

    return Tooltip(
      message: showExpanded ? '' : widget.tooltip,
      waitDuration: const Duration(milliseconds: 420),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const ValueKey('proxies_toolbar_search'),
          behavior: HitTestBehavior.opaque,
          onTap: showExpanded ? null : _expand,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: showExpanded ? 204 : 38,
            height: 38,
            child: _GlassRibbonSurface(
              tokens: tokens,
              borderRadius: 19,
              height: 38,
              padding: showExpanded
                  ? const EdgeInsets.fromLTRB(12, 0, 6, 0)
                  : EdgeInsets.zero,
              child: showExpanded
                  ? Focus(
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.escape) {
                          clearAndCollapse();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: Row(
                        children: [
                          ProxiesToolbarIcon(
                            ProxiesToolbarIconKind.search,
                            size: 17,
                            color: tokens.icon,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focusNode,
                              onChanged: widget.onSearchChanged,
                              style: TextStyle(
                                fontSize: 13,
                                color: tokens.textPrimary,
                              ),
                              cursorColor: tokens.icon,
                              decoration: InputDecoration(
                                isDense: true,
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: widget.tooltip,
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: tokens.textMuted,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          GestureDetector(
                            key: const ValueKey('proxies_toolbar_search_clear'),
                            behavior: HitTestBehavior.opaque,
                            onTap: clearAndCollapse,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tokens.hover,
                              ),
                              child: Icon(
                                QuanXIcons.x,
                                size: 13,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Center(
                      child: ProxiesToolbarIcon(
                        ProxiesToolbarIconKind.search,
                        size: 18,
                        color: _hovered ? tokens.icon : tokens.iconMuted,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
