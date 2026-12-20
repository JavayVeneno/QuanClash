import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'glass.dart';
import 'system.dart';

/// Tracks live macOS window key-focus & accessibility "Reduce Transparency"
/// states driven by `WindowExtPlugin` without triggering broad Riverpod rebuilds.
class MacWindowVisualState {
  MacWindowVisualState._();

  static final ValueNotifier<bool> isKeyWindow = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> reduceTransparency = ValueNotifier<bool>(
    false,
  );
}

/// Apple Concentric Squircle Radii (`R_outer = R_inner + padding`).
class MacGlassRadii {
  const MacGlassRadii._();

  static const double hero = 20;
  static const double popover = 18;
  static const double card = 16;
  static const double panel = 14;
  static const double nav = 10;
  static const double control = 9;
  static const double chip = 8;
  static const double pill = 999;
}

/// Optical color tokens calibrated for real macOS behind-window `NSVisualEffectView`.
@immutable
class MacGlassTokens {
  const MacGlassTokens({
    required this.isDark,
    required this.sidebarWash,
    required this.canvasWash,
    required this.toolbarWash,
    required this.cardTop,
    required this.cardBottom,
    required this.cardHoverTop,
    required this.cardHoverBottom,
    required this.specularRimPeak,
    required this.specularRimEdge,
    required this.hairlineBorder,
    required this.splitSeamPrimary,
    required this.splitSeamHighlight,
    required this.sunkenWell,
    required this.sunkenBorder,
    required this.overlayFill,
    required this.ambientShadow,
    required this.contactShadow,
    required this.hoverSheen,
    required this.accent,
  });

  final bool isDark;
  final Color sidebarWash;
  final Color canvasWash;
  final Color toolbarWash;
  final Color cardTop;
  final Color cardBottom;
  final Color cardHoverTop;
  final Color cardHoverBottom;
  final Color specularRimPeak;
  final Color specularRimEdge;
  final Color hairlineBorder;
  final Color splitSeamPrimary;
  final Color splitSeamHighlight;
  final Color sunkenWell;
  final Color sunkenBorder;
  final Color overlayFill;
  final Color ambientShadow;
  final Color contactShadow;
  final Color hoverSheen;
  final Color accent;

  static const MacGlassTokens lightPorcelain = MacGlassTokens(
    isDark: false,
    sidebarWash: Color(0x52F7F8FC), // 32%
    canvasWash: Color(0xADF5F6FB), // 68%
    toolbarWash: Color(0xC8F7F8FC),
    cardTop: Color(0xC2FFFFFF), // 76%
    cardBottom: Color(0x94FFFFFF), // 58%
    cardHoverTop: Color(0xE0FFFFFF), // 88%
    cardHoverBottom: Color(0xB8FFFFFF), // 72%
    specularRimPeak: Color(0xEBFFFFFF), // 92%
    specularRimEdge: Color(0x40FFFFFF), // 25%
    hairlineBorder: Color(0x140F172A), // 8%
    splitSeamPrimary: Color(0x170F172A), // 9%
    splitSeamHighlight: Color(0x73FFFFFF), // 45%
    sunkenWell: Color(0x0E0F172A), // 5.5%
    sunkenBorder: Color(0x0A0F172A),
    overlayFill: Color(0xB8FFFFFF), // 72%
    ambientShadow: Color(0x0F101828), // 6%
    contactShadow: Color(0x0A101828), // 4%
    hoverSheen: Color(0x12FFFFFF),
    accent: Color(0xFF6C5CE7),
  );

  static const MacGlassTokens darkObsidian = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0x5C10121A), // 36%
    canvasWash: Color(0xA30C0E14), // 64%
    toolbarWash: Color(0xBA0F1219),
    cardTop: Color(0x18FFFFFF), // 9.5%
    cardBottom: Color(0x0EFFFFFF), // 5.5%
    cardHoverTop: Color(0x21FFFFFF), // 13%
    cardHoverBottom: Color(0x14FFFFFF), // 8%
    specularRimPeak: Color(0x38FFFFFF), // 22%
    specularRimEdge: Color(0x0DFFFFFF), // 5%
    hairlineBorder: Color(0x1CFFFFFF), // 11%
    splitSeamPrimary: Color(0x8C000000), // 55%
    splitSeamHighlight: Color(0x0FFFFFFF), // 6%
    sunkenWell: Color(0x47000000), // 28%
    sunkenBorder: Color(0x14FFFFFF), // 8%
    overlayFill: Color(0xBA181B24), // 73%
    ambientShadow: Color(0x61000000), // 38%
    contactShadow: Color(0x47000000), // 28%
    hoverSheen: Color(0x12FFFFFF),
    accent: Color(0xFF7C6FF7),
  );

  static const MacGlassTokens pureOled = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0xE0000000), // 88%
    canvasWash: Color(0xF5000000), // 96%
    toolbarWash: Color(0xEB050608),
    cardTop: Color(0xE012141A),
    cardBottom: Color(0xD10D0F14),
    cardHoverTop: Color(0xF0181B23),
    cardHoverBottom: Color(0xE011141B),
    specularRimPeak: Color(0x24FFFFFF), // 14%
    specularRimEdge: Color(0x08FFFFFF),
    hairlineBorder: Color(0x1AFFFFFF), // 10%
    splitSeamPrimary: Color(0x1AFFFFFF),
    splitSeamHighlight: Color(0x08FFFFFF),
    sunkenWell: Color(0xF2050608),
    sunkenBorder: Color(0x14FFFFFF),
    overlayFill: Color(0xE00A0B0E),
    ambientShadow: Color(0x00000000),
    contactShadow: Color(0x00000000),
    hoverSheen: Color(0x0DFFFFFF),
    accent: Color(0xFF7C6FF7),
  );

  static const MacGlassTokens lightAccessible = MacGlassTokens(
    isDark: false,
    sidebarWash: Color(0xFAF2F3F7),
    canvasWash: Color(0xFAF6F7FB),
    toolbarWash: Color(0xFAF6F7FB),
    cardTop: Color(0xFFFFFFFF),
    cardBottom: Color(0xFFFAFBFD),
    cardHoverTop: Color(0xFFFFFFFF),
    cardHoverBottom: Color(0xFFF3F5FA),
    specularRimPeak: Color(0xFFFFFFFF),
    specularRimEdge: Color(0x66FFFFFF),
    hairlineBorder: Color(0x290F172A),
    splitSeamPrimary: Color(0x290F172A),
    splitSeamHighlight: Color(0x80FFFFFF),
    sunkenWell: Color(0x170F172A),
    sunkenBorder: Color(0x1F0F172A),
    overlayFill: Color(0xFAFFFFFF),
    ambientShadow: Color(0x14101828),
    contactShadow: Color(0x0D101828),
    hoverSheen: Color(0x00FFFFFF),
    accent: Color(0xFF6C5CE7),
  );

  static const MacGlassTokens darkAccessible = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0xFA14161D),
    canvasWash: Color(0xFA101218),
    toolbarWash: Color(0xFA14161D),
    cardTop: Color(0xFA1B1E27),
    cardBottom: Color(0xFA161922),
    cardHoverTop: Color(0xFA222633),
    cardHoverBottom: Color(0xFA1C202B),
    specularRimPeak: Color(0x33FFFFFF),
    specularRimEdge: Color(0x14FFFFFF),
    hairlineBorder: Color(0x2EFFFFFF),
    splitSeamPrimary: Color(0x2EFFFFFF),
    splitSeamHighlight: Color(0x14FFFFFF),
    sunkenWell: Color(0xFA0B0D12),
    sunkenBorder: Color(0x24FFFFFF),
    overlayFill: Color(0xFA171A23),
    ambientShadow: Color(0x55000000),
    contactShadow: Color(0x33000000),
    hoverSheen: Color(0x00FFFFFF),
    accent: Color(0xFF7C6FF7),
  );

  static MacGlassTokens of(BuildContext context, {bool? reduceTransparency}) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final reduced =
        reduceTransparency ?? MacWindowVisualState.reduceTransparency.value;
    if (reduced) {
      return isDark ? darkAccessible : lightAccessible;
    }
    if (isDark && context.glassPlain) {
      return pureOled;
    }
    return isDark ? darkObsidian : lightPorcelain;
  }
}

/// Returns a crisp monospaced style with forced `tabularFigures()` so live
/// speeds, latencies, timers, and PIDs never jitter horizontally on macOS.
TextStyle macMonoStyle(
  TextStyle? base, {
  double? fontSize,
  FontWeight? fontWeight,
  Color? color,
  double? letterSpacing,
}) {
  return (base ?? const TextStyle()).copyWith(
    fontFamily: system.isMacOS ? 'SF Mono' : 'JetBrainsMono',
    fontFamilyFallback: const ['JetBrainsMono', 'Menlo', 'monospace'],
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    fontFeatures: const [ui.FontFeature.tabularFigures()],
  );
}

/// Core macOS Liquid Glass card / surface container.
///
/// Renders translucent gradient fill + 0.5px Retina hairline border + 1px Top
/// Specular Rim + zero-jank isolated `RepaintBoundary` Hover Specular Sheen.
class MacGlassSurface extends StatefulWidget {
  const MacGlassSurface({
    super.key,
    required this.child,
    this.radius = MacGlassRadii.card,
    this.padding,
    this.onTap,
    this.blur = false,
    this.blurSigma = 24,
    this.accentTint,
    this.accentTintAlpha = 0.035,
    this.borderColor,
    this.gradient,
    this.enableHoverSheen = true,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final bool blur;
  final double blurSigma;
  final Color? accentTint;
  final double accentTintAlpha;
  final Color? borderColor;
  final Gradient? gradient;
  final bool enableHoverSheen;
  final bool shadow;

  @override
  State<MacGlassSurface> createState() => _MacGlassSurfaceState();
}

class _MacGlassSurfaceState extends State<MacGlassSurface> {
  final ValueNotifier<Offset?> _pointerNotifier = ValueNotifier<Offset?>(null);
  bool _hovered = false;
  bool _pressed = false;

  @override
  void dispose() {
    _pointerNotifier.dispose();
    super.dispose();
  }

  void _onHover(PointerEvent event) {
    if (!widget.enableHoverSheen || !MacWindowVisualState.isKeyWindow.value) {
      return;
    }
    _pointerNotifier.value = event.localPosition;
  }

  void _onExit(PointerEvent _) {
    _pointerNotifier.value = null;
    if (_hovered || _pressed) {
      setState(() {
        _hovered = false;
        _pressed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: MacWindowVisualState.reduceTransparency,
      builder: (context, reduced, _) {
        final tokens = MacGlassTokens.of(context, reduceTransparency: reduced);
        final tintColor = widget.accentTint ?? Theme.of(context).colorScheme.primary;
        final isInteractive = widget.onTap != null;
        final topColor = Color.alphaBlend(
          tintColor.withValues(alpha: widget.accentTintAlpha),
          _hovered && isInteractive ? tokens.cardHoverTop : tokens.cardTop,
        );
        final bottomColor = Color.alphaBlend(
          tintColor.withValues(alpha: widget.accentTintAlpha * 0.65),
          _hovered && isInteractive ? tokens.cardHoverBottom : tokens.cardBottom,
        );
        final borderRadius = BorderRadius.circular(widget.radius);

        Widget inner = Stack(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                gradient:
                    widget.gradient ??
                    LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [topColor, bottomColor],
                    ),
                border: Border.all(
                  color: widget.borderColor ?? tokens.hairlineBorder,
                  width: 0.75,
                ),
              ),
              padding: widget.padding,
              child: widget.child,
            ),
            // 1px Top Specular Rim + isolated hover sheen in its own RepaintBoundary.
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _MacGlassSpecularPainter(
                      radius: widget.radius,
                      rimPeak: tokens.specularRimPeak,
                      rimEdge: tokens.specularRimEdge,
                      sheenColor: tokens.hoverSheen,
                      pointerListenable: _pointerNotifier,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );

        if (widget.blur && !reduced) {
          inner = BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: widget.blurSigma,
              sigmaY: widget.blurSigma,
            ),
            child: inner,
          );
        }

        inner = ClipRRect(
          borderRadius: borderRadius,
          child: Material(type: MaterialType.transparency, child: inner),
        );

        if (widget.shadow && tokens.ambientShadow.a > 0) {
          inner = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: tokens.ambientShadow,
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: tokens.contactShadow,
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: inner,
          );
        }

        if (isInteractive) {
          inner = AnimatedScale(
            scale: _pressed ? 0.985 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapUp: (_) => setState(() => _pressed = false),
              onTapCancel: () => setState(() => _pressed = false),
              onTap: widget.onTap,
              child: inner,
            ),
          );
        }

        return MouseRegion(
          cursor: isInteractive
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          onEnter: (_) {
            if (!_hovered && (isInteractive || widget.enableHoverSheen)) {
              setState(() => _hovered = true);
            }
          },
          onHover: _onHover,
          onExit: _onExit,
          child: inner,
        );
      },
    );
  }
}

class _MacGlassSpecularPainter extends CustomPainter {
  _MacGlassSpecularPainter({
    required this.radius,
    required this.rimPeak,
    required this.rimEdge,
    required this.sheenColor,
    required this.pointerListenable,
  }) : super(repaint: pointerListenable);

  final double radius;
  final Color rimPeak;
  final Color rimEdge;
  final Color sheenColor;
  final ValueNotifier<Offset?> pointerListenable;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;

    // 1px Top Specular Rim inset cleanly along the top edge.
    final inset = (radius * 0.45).clamp(6.0, size.width * 0.25);
    final rimRect = Rect.fromLTWH(inset, 0.75, size.width - inset * 2, 1.0);
    final rimPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(rimRect.left, 0),
        Offset(rimRect.right, 0),
        [rimEdge, rimPeak, rimPeak, rimEdge],
        const [0.0, 0.25, 0.75, 1.0],
      )
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(rimRect.left, 1.0),
      Offset(rimRect.right, 1.0),
      rimPaint,
    );

    // Subtle radial specular sheen following cursor without rebuilding child tree.
    final pos = pointerListenable.value;
    if (pos != null && sheenColor.a > 0) {
      final sheenRadius = (size.shortestSide * 0.85).clamp(72.0, 180.0);
      final sheenPaint = Paint()
        ..shader = ui.Gradient.radial(
          pos,
          sheenRadius,
          [sheenColor, sheenColor.withValues(alpha: 0)],
        );
      canvas.drawCircle(pos, sheenRadius, sheenPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MacGlassSpecularPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.rimPeak != rimPeak ||
        oldDelegate.rimEdge != rimEdge ||
        oldDelegate.sheenColor != sheenColor;
  }
}

/// 40×22pt Apple macOS Sequoia/Tahoe liquid toggle switch with press stretch.
class MacGlassToggle extends StatefulWidget {
  const MacGlassToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.disabled = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final bool disabled;

  @override
  State<MacGlassToggle> createState() => _MacGlassToggleState();
}

class _MacGlassToggleState extends State<MacGlassToggle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final active = widget.activeColor ?? tokens.accent;
    final enabled = !widget.disabled && widget.onChanged != null;
    final trackColor = widget.value
        ? active
        : (tokens.isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0x260F172A));

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? () => widget.onChanged!(!widget.value) : null,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 40,
            height: 22,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(MacGlassRadii.pill),
              color: trackColor,
              border: Border.all(
                color: widget.value
                    ? Colors.white.withValues(alpha: 0.22)
                    : tokens.hairlineBorder,
                width: 0.75,
              ),
              boxShadow: widget.value
                  ? [
                      BoxShadow(
                        color: active.withValues(alpha: 0.30),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              alignment: widget.value
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                curve: Curves.easeOut,
                width: _pressed ? 22 : 18,
                height: 18,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(MacGlassRadii.pill),
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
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

/// Concaved glass segmented control with spring-sliding specular glass thumb.
class MacGlassSegmentedControl<T> extends StatelessWidget {
  const MacGlassSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.height = 34,
  });

  final List<T> items;
  final T selected;
  final String Function(T item) labelBuilder;
  final ValueChanged<T> onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final selectedIndex = items.indexOf(selected).clamp(0, items.length - 1);

    return Container(
      height: height,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: tokens.sunkenWell,
        borderRadius: BorderRadius.circular(MacGlassRadii.nav),
        border: Border.all(color: tokens.sunkenBorder, width: 0.75),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = items.isEmpty ? 1 : items.length;
          final slotWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: selectedIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(MacGlassRadii.chip),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: tokens.isDark
                          ? [
                              Colors.white.withValues(alpha: 0.16),
                              Colors.white.withValues(alpha: 0.10),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.96),
                              Colors.white.withValues(alpha: 0.84),
                            ],
                    ),
                    border: Border.all(
                      color: tokens.isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.black.withValues(alpha: 0.06),
                      width: 0.75,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: tokens.isDark ? 0.28 : 0.08,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final item in items)
                    Expanded(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelected(item),
                          child: Center(
                            child: Text(
                              labelBuilder(item),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: item == selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: item == selected
                                        ? (tokens.isDark
                                              ? Colors.white
                                              : const Color(0xFF131519))
                                        : (tokens.isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.62,
                                                )
                                              : const Color(0xFF646B76)),
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Compact macOS Tahoe capsule pill (Live Status Pill, ⌘K search, badges).
class MacGlassPill extends StatefulWidget {
  const MacGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.accentTint,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? accentTint;

  @override
  State<MacGlassPill> createState() => _MacGlassPillState();
}

class _MacGlassPillState extends State<MacGlassPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final baseFill = tokens.isDark
        ? Colors.white.withValues(alpha: _hovered ? 0.13 : 0.08)
        : Colors.white.withValues(alpha: _hovered ? 0.88 : 0.72);
    final fill = widget.accentTint != null
        ? Color.alphaBlend(widget.accentTint!.withValues(alpha: 0.12), baseFill)
        : baseFill;

    Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(MacGlassRadii.pill),
        border: Border.all(
          color: widget.accentTint != null
              ? widget.accentTint!.withValues(alpha: 0.28)
              : tokens.hairlineBorder,
          width: 0.75,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.contactShadow,
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: widget.child,
    );

    if (widget.onTap != null) {
      content = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: content,
        ),
      );
    }

    return content;
  }
}
