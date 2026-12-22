import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:quanclash/common/common.dart';
import 'package:quanclash/enum/enum.dart';
import 'package:quanclash/panel/panel_state.dart';
import 'package:quanclash/widgets/mobius_icon.dart';
import 'package:quanclash/widgets/text.dart';

import 'panel_body.dart';

/// macOS Control-Center-style Liquid Glass popover rendered inside the
/// borderless transparent `.popover` `NSPanel` directly beneath the menu bar icon.
class MacPopoverPanelBody extends StatelessWidget {
  const MacPopoverPanelBody({
    super.key,
    required this.state,
    required this.actions,
  });

  final PanelState state;
  final PanelActions actions;

  CoreStatus get _coreStatus => CoreStatus.values.firstWhere(
    (s) => s.name == state.coreStatus,
    orElse: () => CoreStatus.disconnected,
  );

  String _speedText(num value) {
    final t = value.traffic;
    return '${t.value}${t.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final quanX = context.quanX;
    final l10n = context.appLocalizations;
    final coreStatus = _coreStatus;
    final isConnected = coreStatus == CoreStatus.connected;
    final statusColor = switch (coreStatus) {
      CoreStatus.connected => const Color(0xFF34C759),
      CoreStatus.connecting => const Color(0xFFFF9500),
      _ => quanX.textTertiary,
    };
    final statusLabel = switch (coreStatus) {
      CoreStatus.connected => l10n.connected,
      CoreStatus.connecting => l10n.connecting,
      _ => l10n.disconnected,
    };

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): actions.onHide,
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true): () =>
            actions.onOpenMain(null),
        const SingleActivator(LogicalKeyboardKey.keyQ, meta: true):
            actions.onExit,
      },
      child: Focus(
        autofocus: true,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MacGlassRadii.popover),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: tokens.isDark
                  ? [
                      const Color(0x88141722),
                      const Color(0x9910131D),
                    ]
                  : [
                      const Color(0xB8F8F9FD),
                      const Color(0xC8F2F4FA),
                    ],
            ),
            border: Border.all(
              color: tokens.isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.white.withValues(alpha: 0.85),
              width: 0.75,
            ),
          ),
          child: Column(
            children: [
              // Header: live status dot + QuanClash + mono up/down speeds + gear
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusColor,
                        boxShadow: isConnected
                            ? [
                                BoxShadow(
                                  color: statusColor.withValues(alpha: 0.55),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      appName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '↑ ${_speedText(state.up)}  ↓ ${_speedText(state.down)}',
                      style: macMonoStyle(
                        Theme.of(context).textTheme.labelSmall,
                        fontSize: 10.5,
                        color: quanX.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _PopoverMiniIconButton(
                      symbol: MacSFSymbols.settings,
                      fallback: QuanXIcons.settings,
                      tooltip: l10n.settings,
                      onTap: () => actions.onOpenMain(PageLabel.settings),
                    ),
                    const SizedBox(width: 2),
                    _PopoverMiniIconButton(
                      symbol: MacSFSymbols.close,
                      fallback: QuanXIcons.x,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onTap: actions.onHide,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                  child: Column(
                    children: [
                      // Hero Connection Capsule
                      MacGlassSurface(
                        radius: MacGlassRadii.panel,
                        shadow: false,
                        accentTint: isConnected ? statusColor : tokens.accent,
                        accentTintAlpha: 0.08,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                state.isStart
                                    ? '$statusLabel · ${utils.getTimeText(state.runTime)}'
                                    : statusLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: macMonoStyle(
                                  Theme.of(context).textTheme.bodySmall,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: quanX.textPrimary,
                                ),
                              ),
                            ),
                            MacGlassToggle(
                              value: state.isStart,
                              activeColor: const Color(0xFF34C759),
                              onChanged: (_) => actions.onToggleStart(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 9),
                      // Mode Segmented Control
                      MacGlassSegmentedControl<Mode>(
                        items: Mode.values,
                        selected: state.outboundMode,
                        height: 32,
                        pillShape: true,
                        labelBuilder: (m) => Intl.message(m.name),
                        onSelected: actions.onModeChanged,
                      ),
                      const SizedBox(height: 9),
                      // Control Center Dual Square Tiles: System Proxy + VIF TUN
                      Row(
                        children: [
                          Expanded(
                            child: _ControlCenterTile(
                              symbol: MacSFSymbols.proxies,
                              fallback: QuanXIcons.shuffle,
                              title: l10n.systemProxy,
                              subtitle: state.systemProxy
                                  ? (state.port > 0
                                        ? '${l10n.macPopoverEnabled} · :${state.port}'
                                        : l10n.macPopoverEnabled)
                                  : l10n.macPopoverDisabled,
                              active: state.systemProxy,
                              activeColor: tokens.accent,
                              onTap: () => actions.onSystemProxyChanged(
                                !state.systemProxy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _ControlCenterTile(
                              symbol: MacSFSymbols.quality,
                              fallback: QuanXIcons.shield,
                              title: l10n.tun,
                              subtitle: state.tun
                                  ? l10n.macPopoverVifActive
                                  : l10n.macPopoverVifOff,
                              active: state.tun,
                              activeColor: const Color(0xFF34C759),
                              onTap: () => actions.onTunChanged(!state.tun),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (state.isChain &&
                          state.proxyName?.isNotEmpty == true) ...[
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => actions.onOpenMain(PageLabel.proxies),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.accent.withValues(
                                  alpha: tokens.isDark ? 0.18 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(
                                  MacGlassRadii.nav,
                                ),
                                border: Border.all(
                                  color: tokens.accent.withValues(alpha: 0.35),
                                  width: 0.75,
                                ),
                              ),
                              child: Row(
                                children: [
                                  MobiusIcon(size: 14, color: tokens.accent),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      state.proxyName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: quanX.textPrimary,
                                          ),
                                    ),
                                  ),
                                  if (state.chainSummary?.isNotEmpty == true)
                                    Text(
                                      state.chainSummary!,
                                      style: macMonoStyle(
                                        Theme.of(context).textTheme.labelSmall,
                                        fontSize: 10,
                                        color: tokens.accent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      // Inline Quick Proxy Switcher
                      Row(
                        children: [
                          Text(
                            state.groupName?.isNotEmpty == true
                                ? '${l10n.macPopoverQuickSwitch} · ${state.groupName}'
                                : l10n.macPopoverQuickSwitch,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: quanX.textSecondary,
                                ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => actions.onOpenMain(PageLabel.proxies),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: Text(
                                l10n.macPopoverAll,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontSize: 11,
                                      color: tokens.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: tokens.sunkenWell,
                            borderRadius: BorderRadius.circular(
                              MacGlassRadii.panel,
                            ),
                            border: Border.all(
                              color: tokens.hairlineBorder,
                              width: 0.75,
                            ),
                          ),
                          child: state.quickProxies.isEmpty
                              ? Center(
                                  child: GestureDetector(
                                    onTap: () =>
                                        actions.onOpenMain(PageLabel.proxies),
                                    child: Text(
                                      state.proxyName ??
                                          l10n.macPopoverChooseNode,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: quanX.textSecondary),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(4),
                                  itemCount: state.quickProxies.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: tokens.hairlineBorder.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                  itemBuilder: (context, index) {
                                    final item = state.quickProxies[index];
                                    final selected =
                                        item.name == state.proxyName;
                                    return _QuickProxyRow(
                                      proxy: item,
                                      selected: selected,
                                      onTap: () {
                                        final grp = state.groupName;
                                        if (grp != null &&
                                            grp.isNotEmpty &&
                                            actions.onSelectProxy != null) {
                                          actions.onSelectProxy!(
                                            grp,
                                            item.name,
                                          );
                                        } else {
                                          actions.onOpenMain(PageLabel.proxies);
                                        }
                                      },
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Clean Bottom Glass Footer
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: tokens.hairlineBorder, width: 0.75),
                  ),
                ),
                child: Row(
                  children: [
                    _FooterTextAction(
                      label: l10n.macPopoverOpenMain,
                      onTap: () => actions.onOpenMain(null),
                    ),
                    const Spacer(),
                    _FooterTextAction(
                      label: l10n.macPopoverQuit,
                      destructive: true,
                      onTap: actions.onExit,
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

class _ControlCenterTile extends StatefulWidget {
  const _ControlCenterTile({
    required this.symbol,
    required this.fallback,
    required this.title,
    required this.subtitle,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final String symbol;
  final IconData fallback;
  final String title;
  final String subtitle;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  State<_ControlCenterTile> createState() => _ControlCenterTileState();
}

class _ControlCenterTileState extends State<_ControlCenterTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final bgTop = widget.active
        ? widget.activeColor.withValues(alpha: tokens.isDark ? 0.34 : 0.18)
        : (tokens.isDark
              ? Colors.white.withValues(alpha: _hovered ? 0.11 : 0.07)
              : Colors.white.withValues(alpha: _hovered ? 0.85 : 0.68));
    final bgBottom = widget.active
        ? widget.activeColor.withValues(alpha: tokens.isDark ? 0.20 : 0.10)
        : (tokens.isDark
              ? Colors.white.withValues(alpha: _hovered ? 0.08 : 0.045)
              : Colors.white.withValues(alpha: _hovered ? 0.72 : 0.56));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MacGlassRadii.panel),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [bgTop, bgBottom],
            ),
            border: Border.all(
              color: widget.active
                  ? widget.activeColor.withValues(alpha: 0.45)
                  : tokens.hairlineBorder,
              width: 0.75,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.active
                      ? widget.activeColor
                      : (tokens.isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.07)),
                ),
                child: Center(
                  child: MacIcon(
                    widget.symbol,
                    fallback: widget.fallback,
                    size: 14,
                    color: widget.active
                        ? Colors.white
                        : context.quanX.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: macMonoStyle(
                  Theme.of(context).textTheme.labelSmall,
                  fontSize: 10.5,
                  color: widget.active
                      ? (tokens.isDark
                            ? Colors.white.withValues(alpha: 0.85)
                            : widget.activeColor)
                      : context.quanX.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickProxyRow extends StatefulWidget {
  const _QuickProxyRow({
    required this.proxy,
    required this.selected,
    required this.onTap,
  });

  final PanelQuickProxy proxy;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_QuickProxyRow> createState() => _QuickProxyRowState();
}

class _QuickProxyRowState extends State<_QuickProxyRow> {
  bool _hovered = false;

  Color _delayColor(int? delay) {
    if (delay == null || delay <= 0) return const Color(0xFF8E95A2);
    if (delay < 120) return const Color(0xFF34C759);
    if (delay < 260) return const Color(0xFFFF9500);
    return const Color(0xFFFF5A5F);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final delay = widget.proxy.delay;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: widget.selected
                ? tokens.accent.withValues(alpha: tokens.isDark ? 0.24 : 0.13)
                : (_hovered
                      ? (tokens.isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04))
                      : Colors.transparent),
          ),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.selected
                      ? const Color(0xFF34C759)
                      : _delayColor(delay),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: EmojiText(
                  widget.proxy.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: widget.selected
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
              if (delay != null && delay > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '${delay}ms',
                  style: macMonoStyle(
                    Theme.of(context).textTheme.labelSmall,
                    fontSize: 10.5,
                    color: _delayColor(delay),
                  ),
                ),
              ],
              if (widget.selected) ...[
                const SizedBox(width: 6),
                MacIcon(
                  MacSFSymbols.check,
                  fallback: QuanXIcons.check,
                  size: 12.5,
                  color: tokens.accent,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PopoverMiniIconButton extends StatelessWidget {
  const _PopoverMiniIconButton({
    required this.symbol,
    required this.fallback,
    required this.tooltip,
    required this.onTap,
  });

  final String symbol;
  final IconData fallback;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: MacIcon(
              symbol,
              fallback: fallback,
              size: 14.5,
              color: context.quanX.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterTextAction extends StatelessWidget {
  const _FooterTextAction({
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Text(
            label,
            style: macMonoStyle(
              Theme.of(context).textTheme.labelSmall,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: destructive
                  ? context.quanX.textSecondary
                  : context.quanX.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
