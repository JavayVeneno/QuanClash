import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'system.dart';

/// Tracks live macOS window key-focus, accessibility "Reduce Transparency",
/// OS version, and native window corner radius driven by `WindowExtPlugin`
/// without triggering broad Riverpod rebuilds.
class MacWindowVisualState {
  MacWindowVisualState._();

  static final ValueNotifier<bool> isKeyWindow = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> reduceTransparency = ValueNotifier<bool>(
    false,
  );
  static final ValueNotifier<int> osMajorVersion = ValueNotifier<int>(15);
  static final ValueNotifier<double> windowCornerRadius = ValueNotifier<double>(
    14.0,
  );

  /// Inset margin around the floating Liquid Glass Side Rail.
  static double get railMargin => osMajorVersion.value >= 26 ? 10.0 : 8.0;

  /// Exact concentric corner radius for the floating Side Rail:
  /// `R_rail = R_window - railMargin`.
  static double get concentricRailRadius =>
      (windowCornerRadius.value - railMargin).clamp(10.0, 20.0);

  /// Exact concentric corner radius for selected nav pills inside the Side Rail:
  /// `R_nav = R_rail - padding`.
  static double get concentricNavRadius =>
      (concentricRailRadius - 5.0).clamp(8.0, 14.0);
}

/// Loads and caches the Impeller (Metal) Liquid Glass surface rim GLSL FragmentProgram.
class _MacLiquidGlassShader {
  static ui.FragmentProgram? _program;
  static bool _loading = false;
  static bool _failed = false;
  static final ValueNotifier<int> readyTick = ValueNotifier<int>(0);

  static ui.FragmentProgram? get program {
    if (_program == null && !_loading && !_failed) {
      _loading = true;
      ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag')
          .then((p) {
            _program = p;
            _loading = false;
            readyTick.value++;
          })
          .catchError((_) {
            _failed = true;
            _loading = false;
          });
    }
    return _program;
  }
}

/// Loads and caches the Impeller (Metal) real-time optical refraction & chromatic
/// dispersion ImageFilter FragmentProgram (`shaders/liquid_glass_refract.frag`).
class _MacLiquidRefractShader {
  static ui.FragmentProgram? _program;
  static bool _loading = false;
  static bool _failed = false;
  static final ValueNotifier<int> readyTick = ValueNotifier<int>(0);

  static ui.FragmentProgram? get program {
    if (!ui.ImageFilter.isShaderFilterSupported) {
      return null;
    }
    if (_program == null && !_loading && !_failed) {
      _loading = true;
      ui.FragmentProgram.fromAsset('shaders/liquid_glass_refract.frag')
          .then((p) {
            _program = p;
            _loading = false;
            readyTick.value++;
          })
          .catchError((_) {
            _failed = true;
            _loading = false;
          });
    }
    return _program;
  }
}

/// Apple Concentric Squircle Radii (`R_outer = R_inner + padding`).
class MacGlassRadii {
  const MacGlassRadii._();

  static const double hero = 20;
  static const double popover = 18;
  static const double card = 14;
  static const double panel = 14;
  static const double nav = 10;
  static const double control = 10;
  static const double chip = 8;
  static const double pill = 999;
}

/// Optical color tokens strictly separated into:
/// 1. Control & Navigation Layer (`glassTop` / `glassBottom` / `specularRim*`)
/// 2. Content Layer (`contentFill` / `contentHover` / `contentBorder` — crisp, high-contrast, NO glass-on-glass)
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
    required this.contentFill,
    required this.contentHover,
    required this.contentBorder,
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
  final Color contentFill;
  final Color contentHover;
  final Color contentBorder;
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
    sidebarWash: Color(0x52FFFFFF),
    canvasWash: Color(0x42FFFFFF),
    toolbarWash: Color(0x6EFFFFFF),
    cardTop: Color(0x73FFFFFF),
    cardBottom: Color(0x2BFFFFFF),
    cardHoverTop: Color(0x8CFFFFFF),
    cardHoverBottom: Color(0x42FFFFFF),
    contentFill: Color(0x75FFFFFF),
    contentHover: Color(0x94FFFFFF),
    contentBorder: Color(0xA8FFFFFF),
    specularRimPeak: Color(0xFAFFFFFF),
    specularRimEdge: Color(0x80BAE6FD),
    hairlineBorder: Color(0xB3FFFFFF),
    splitSeamPrimary: Color(0x1F0F172A),
    splitSeamHighlight: Color(0x99FFFFFF),
    sunkenWell: Color(0x140F172A),
    sunkenBorder: Color(0x24FFFFFF),
    overlayFill: Color(0x85FFFFFF),
    ambientShadow: Color(0x1C101828),
    contactShadow: Color(0x0F101828),
    hoverSheen: Color(0x66FFFFFF),
    accent: Color(0xFF6C5CE7),
  );

  static const MacGlassTokens darkObsidian = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0x38121624),
    canvasWash: Color(0x4D0F121E),
    toolbarWash: Color(0x52121624),
    cardTop: Color(0x36FFFFFF),
    cardBottom: Color(0x0EFFFFFF),
    cardHoverTop: Color(0x47FFFFFF),
    cardHoverBottom: Color(0x1AFFFFFF),
    contentFill: Color(0x2BFFFFFF),
    contentHover: Color(0x3DFFFFFF),
    contentBorder: Color(0x47FFFFFF),
    specularRimPeak: Color(0x9EFFFFFF),
    specularRimEdge: Color(0x477DD3FC),
    hairlineBorder: Color(0x57FFFFFF),
    splitSeamPrimary: Color(0x66000000),
    splitSeamHighlight: Color(0x26FFFFFF),
    sunkenWell: Color(0x33000000),
    sunkenBorder: Color(0x24FFFFFF),
    overlayFill: Color(0x7A121626),
    ambientShadow: Color(0x6E000000),
    contactShadow: Color(0x4D000000),
    hoverSheen: Color(0x36FFFFFF),
    accent: Color(0xFF7C6FF7),
  );

  static const MacGlassTokens pureOled = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0xE008090D),
    canvasWash: Color(0xF5000000),
    toolbarWash: Color(0xEB0A0C12),
    cardTop: Color(0xE0141720),
    cardBottom: Color(0xD10E1017),
    cardHoverTop: Color(0xF01A1E29),
    cardHoverBottom: Color(0xE0131620),
    contentFill: Color(0xFF12141B),
    contentHover: Color(0xFF191C26),
    contentBorder: Color(0x1AFFFFFF),
    specularRimPeak: Color(0x2EFFFFFF),
    specularRimEdge: Color(0x0AFFFFFF),
    hairlineBorder: Color(0x1EFFFFFF),
    splitSeamPrimary: Color(0x1AFFFFFF),
    splitSeamHighlight: Color(0x08FFFFFF),
    sunkenWell: Color(0xF2050608),
    sunkenBorder: Color(0x14FFFFFF),
    overlayFill: Color(0xE00A0B0E),
    ambientShadow: Color(0x00000000),
    contactShadow: Color(0x00000000),
    hoverSheen: Color(0x10FFFFFF),
    accent: Color(0xFF7C6FF7),
  );

  static const MacGlassTokens lightAccessible = MacGlassTokens(
    isDark: false,
    sidebarWash: Color(0xFFF6F7FB),
    canvasWash: Color(0xFFF3F4F8),
    toolbarWash: Color(0xFFFFFFFF),
    cardTop: Color(0xFFFFFFFF),
    cardBottom: Color(0xFFFAFBFD),
    cardHoverTop: Color(0xFFFFFFFF),
    cardHoverBottom: Color(0xFFF3F5FA),
    contentFill: Color(0xFFFFFFFF),
    contentHover: Color(0xFFF8F9FD),
    contentBorder: Color(0x260F172A),
    specularRimPeak: Color(0xFFFFFFFF),
    specularRimEdge: Color(0x66FFFFFF),
    hairlineBorder: Color(0x290F172A),
    splitSeamPrimary: Color(0x290F172A),
    splitSeamHighlight: Color(0x80FFFFFF),
    sunkenWell: Color(0x170F172A),
    sunkenBorder: Color(0x1F0F172A),
    overlayFill: Color(0xFFFFFFFF),
    ambientShadow: Color(0x14101828),
    contactShadow: Color(0x0D101828),
    hoverSheen: Color(0x00FFFFFF),
    accent: Color(0xFF6C5CE7),
  );

  static const MacGlassTokens darkAccessible = MacGlassTokens(
    isDark: true,
    sidebarWash: Color(0xFF1A1D26),
    canvasWash: Color(0xFF12141B),
    toolbarWash: Color(0xFF1C202B),
    cardTop: Color(0xFF1F2330),
    cardBottom: Color(0xFF1A1E29),
    cardHoverTop: Color(0xFF262B3A),
    cardHoverBottom: Color(0xFF202533),
    contentFill: Color(0xFF1A1D27),
    contentHover: Color(0xFF222634),
    contentBorder: Color(0x2BFFFFFF),
    specularRimPeak: Color(0x33FFFFFF),
    specularRimEdge: Color(0x14FFFFFF),
    hairlineBorder: Color(0x2EFFFFFF),
    splitSeamPrimary: Color(0x2EFFFFFF),
    splitSeamHighlight: Color(0x14FFFFFF),
    sunkenWell: Color(0xFF0C0E14),
    sunkenBorder: Color(0x24FFFFFF),
    overlayFill: Color(0xFF1B1F2A),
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

/// Translucent Pure Liquid Glass content card surface.
///
/// Rides directly over the native AppKit behind-window vibrancy layer so cards
/// stay crystal-clear and luminous with crisp top specular rims and subtle
/// bottom chromatic bounce, without spawning per-card `BackdropFilter` layers
/// during 120Hz scrolling. Automatically falls back to solid high-contrast
/// surfaces when macOS Reduce Transparency or Pure OLED is enabled.
class MacContentSurface extends StatefulWidget {
  const MacContentSurface({
    super.key,
    required this.child,
    this.radius = MacGlassRadii.card,
    this.padding,
    this.onTap,
    this.selected = false,
    this.accentColor,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final bool selected;
  final Color? accentColor;

  @override
  State<MacContentSurface> createState() => _MacContentSurfaceState();
}

class _MacContentSurfaceState extends State<MacContentSurface> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        MacWindowVisualState.reduceTransparency,
        MacWindowVisualState.isKeyWindow,
      ]),
      builder: (context, _) {
        final reduced = MacWindowVisualState.reduceTransparency.value;
        final isKey = MacWindowVisualState.isKeyWindow.value;
        final tokens = MacGlassTokens.of(context, reduceTransparency: reduced);
        final pureGlass = !reduced && !(tokens.isDark && context.glassPlain);
        final accent = widget.accentColor ?? tokens.accent;
        final interactive = widget.onTap != null;
        final borderRadius = BorderRadius.circular(widget.radius);

        final baseTop = _hovered && interactive
            ? tokens.contentHover
            : tokens.contentFill;
        final baseBottom = pureGlass
            ? baseTop.withValues(alpha: baseTop.a * (tokens.isDark ? 0.42 : 0.50))
            : baseTop;
        final fillTop = widget.selected
            ? Color.alphaBlend(
                accent.withValues(alpha: tokens.isDark ? 0.24 : 0.12),
                baseTop,
              )
            : baseTop;
        final fillBottom = widget.selected
            ? Color.alphaBlend(
                accent.withValues(alpha: tokens.isDark ? 0.14 : 0.06),
                baseBottom,
              )
            : baseBottom;
        final border = widget.selected
            ? accent.withValues(alpha: tokens.isDark ? 0.72 : 0.62)
            : (_hovered && interactive
                  ? (tokens.isDark
                        ? Colors.white.withValues(alpha: 0.42)
                        : Colors.white.withValues(alpha: 0.88))
                  : tokens.contentBorder);

        Widget inner = AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: pureGlass ? null : fillTop,
            gradient: pureGlass
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [fillTop, fillBottom],
                  )
                : null,
            borderRadius: borderRadius,
            border: Border.all(
              color: border,
              width: widget.selected ? 1.15 : 0.9,
            ),
          ),
          child: widget.child,
        );

        if (pureGlass) {
          inner = Stack(
            children: [
              inner,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MacGlassCardRimPainter(
                      radius: widget.radius,
                      isDark: tokens.isDark,
                      isActive: isKey,
                      selected: widget.selected,
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        Widget content = ClipRRect(
          borderRadius: borderRadius,
          child: Material(type: MaterialType.transparency, child: inner),
        );

        if (tokens.ambientShadow.a > 0) {
          content = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                if (!tokens.isDark)
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: widget.selected ? 0.11 : 0.08,
                    ),
                    blurRadius: widget.selected ? 18 : 14,
                    offset: const Offset(0, 5),
                  ),
                if (tokens.isDark)
                  BoxShadow(
                    color: (widget.selected ? accent : Colors.black).withValues(
                      alpha: widget.selected ? 0.22 : 0.28,
                    ),
                    blurRadius: widget.selected ? 18 : 16,
                    offset: const Offset(0, 6),
                  ),
              ],
            ),
            child: content,
          );
        }

        if (interactive) {
          content = AnimatedScale(
            scale: _pressed ? 0.985 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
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
                child: content,
              ),
            ),
          );
        }

        return content;
      },
    );
  }
}

class _MacGlassCardRimPainter extends CustomPainter {
  const _MacGlassCardRimPainter({
    required this.radius,
    required this.isDark,
    required this.isActive,
    required this.selected,
  });

  final double radius;
  final bool isDark;
  final bool isActive;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      Radius.circular((radius - 0.75).clamp(2.0, radius)),
    );
    final strength = isActive ? 1.0 : 0.55;

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width * 0.6, size.height),
        isDark
            ? [
                Colors.white.withValues(alpha: 0.46 * strength),
                const Color(0xFF7DD3FC).withValues(alpha: 0.16 * strength),
                const Color(0xFFA78BFA).withValues(alpha: 0.24 * strength),
              ]
            : [
                Colors.white.withValues(alpha: 0.92 * strength),
                const Color(0xFFBAE6FD).withValues(alpha: 0.34 * strength),
                const Color(0xFFA78BFA).withValues(alpha: 0.24 * strength),
              ],
        const [0.0, 0.52, 1.0],
      );
    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _MacGlassCardRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.isDark != isDark ||
      oldDelegate.isActive != isActive ||
      oldDelegate.selected != selected;
}

/// CONTROL & NAVIGATION LAYER: Apple macOS 26 Tahoe Pure Liquid Glass surface.
///
/// Combines real-time Impeller (Metal) optical backdrop refraction + chromatic
/// dispersion (`shaders/liquid_glass_refract.frag` via `ui.ImageFilter.shader`)
/// with the specular bevel & cursor-following sheen shader (`shaders/liquid_glass.frag`),
/// jelly spring press feedback, and automatic graceful degradation when unfocused,
/// on Skia/tests, or when Reduce Transparency is enabled.
class MacGlassSurface extends StatefulWidget {
  const MacGlassSurface({
    super.key,
    required this.child,
    this.radius = MacGlassRadii.card,
    this.padding,
    this.onTap,
    this.blur = true,
    this.blurSigma = 16,
    this.refract = true,
    this.refractionStrength = 1.0,
    this.backdropKey,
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
  final bool refract;
  final double refractionStrength;
  final BackdropKey? backdropKey;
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
  ui.FragmentShader? _refractShader;
  ui.FragmentProgram? _refractProgramOwner;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void dispose() {
    _refractShader?.dispose();
    _refractShader = null;
    _refractProgramOwner = null;
    _pointerNotifier.dispose();
    super.dispose();
  }

  ui.FragmentShader? _obtainRefractShader(ui.FragmentProgram? program) {
    if (program == null) return null;
    if (_refractProgramOwner != program || _refractShader == null) {
      _refractShader?.dispose();
      _refractShader = program.fragmentShader();
      _refractProgramOwner = program;
    }
    return _refractShader;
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
    return ListenableBuilder(
      listenable: Listenable.merge([
        MacWindowVisualState.reduceTransparency,
        MacWindowVisualState.isKeyWindow,
        _MacLiquidGlassShader.readyTick,
        _MacLiquidRefractShader.readyTick,
      ]),
      builder: (context, _) {
        final reduced = MacWindowVisualState.reduceTransparency.value;
        final isKey = MacWindowVisualState.isKeyWindow.value;
        final tokens = MacGlassTokens.of(context, reduceTransparency: reduced);
        final tintColor =
            widget.accentTint ?? Theme.of(context).colorScheme.primary;
        final isInteractive = widget.onTap != null;

        // Smooth unfocused degradation: calmer translucency while preserving Liquid Glass depth.
        final topBase = !isKey && !reduced
            ? (tokens.isDark
                  ? const Color(0x4A181C2A)
                  : const Color(0x80F6F8FC))
            : (_hovered && isInteractive ? tokens.cardHoverTop : tokens.cardTop);
        final bottomBase = !isKey && !reduced
            ? (tokens.isDark
                  ? const Color(0x2E141724)
                  : const Color(0x4CEFF3FA))
            : (_hovered && isInteractive
                  ? tokens.cardHoverBottom
                  : tokens.cardBottom);

        final topColor = Color.alphaBlend(
          tintColor.withValues(alpha: widget.accentTintAlpha),
          topBase,
        );
        final bottomColor = Color.alphaBlend(
          tintColor.withValues(alpha: widget.accentTintAlpha * 0.65),
          bottomBase,
        );
        final borderRadius = BorderRadius.circular(widget.radius);
        final program = reduced ? null : _MacLiquidGlassShader.program;
        final refractProgram = reduced || !widget.refract
            ? null
            : _MacLiquidRefractShader.program;

        Widget inner = Stack(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                gradient:
                    widget.gradient ??
                    LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [topColor, bottomColor],
                    ),
                border: Border.all(
                  color: widget.borderColor ?? tokens.hairlineBorder,
                  width: 0.9,
                ),
              ),
              padding: widget.padding,
              child: widget.child,
            ),
            if (!reduced)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MacLiquidGlassOpticalPainter(
                        program: program,
                        radius: widget.radius,
                        isDark: tokens.isDark,
                        isActive: isKey,
                        hovered: _hovered,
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
          final sigma = isKey ? widget.blurSigma : widget.blurSigma * 0.55;
          final blurFilter = ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: ui.TileMode.clamp,
          );
          final refractShader = widget.backdropKey == null
              ? _obtainRefractShader(refractProgram)
              : null;
          if (refractShader != null && ui.ImageFilter.isShaderFilterSupported) {
            final dpr = MediaQuery.devicePixelRatioOf(context);
            // Uniform 0..1 (`uSize`) are bound automatically by Impeller.
            refractShader
              ..setFloat(0, 1.0)
              ..setFloat(1, 1.0)
              ..setFloat(2, widget.radius * dpr)
              ..setFloat(3, dpr)
              ..setFloat(4, tokens.isDark ? 1.0 : 0.0)
              ..setFloat(5, isKey ? 1.0 : 0.0)
              ..setFloat(6, widget.refractionStrength);
            final composed = ui.ImageFilter.compose(
              outer: ui.ImageFilter.shader(refractShader),
              inner: blurFilter,
            );
            inner = BackdropFilter(filter: composed, child: inner);
          } else {
            inner = widget.backdropKey != null
                ? BackdropFilter.grouped(
                    filter: blurFilter,
                    child: inner,
                  )
                : BackdropFilter(filter: blurFilter, child: inner);
          }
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
                  color: tokens.ambientShadow.withValues(
                    alpha: isKey ? tokens.ambientShadow.a : tokens.ambientShadow.a * 0.5,
                  ),
                  blurRadius: isKey ? 24 : 12,
                  offset: Offset(0, isKey ? 8 : 4),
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
          // Subtle jelly spring press feedback
          inner = AnimatedScale(
            scale: _pressed ? 0.968 : 1.0,
            duration: Duration(milliseconds: _pressed ? 90 : 220),
            curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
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

class _MacLiquidGlassOpticalPainter extends CustomPainter {
  _MacLiquidGlassOpticalPainter({
    required this.program,
    required this.radius,
    required this.isDark,
    required this.isActive,
    required this.hovered,
    required this.rimPeak,
    required this.rimEdge,
    required this.sheenColor,
    required this.pointerListenable,
  }) : super(repaint: pointerListenable);

  final ui.FragmentProgram? program;
  final double radius;
  final bool isDark;
  final bool isActive;
  final bool hovered;
  final Color rimPeak;
  final Color rimEdge;
  final Color sheenColor;
  final ValueNotifier<Offset?> pointerListenable;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final pos = pointerListenable.value;

    // Prefer Impeller (Metal) GLSL fragment shader for genuine SDF edge lensing
    // refraction, top-left specular highlight, bottom bounce, and cursor sheen.
    if (program != null) {
      final shader = program!.fragmentShader();
      shader.setFloat(0, size.width);
      shader.setFloat(1, size.height);
      shader.setFloat(2, radius);
      shader.setFloat(3, pos?.dx ?? -1.0);
      shader.setFloat(4, pos?.dy ?? -1.0);
      shader.setFloat(5, isDark ? 1.0 : 0.0);
      shader.setFloat(6, isActive ? 1.0 : 0.0);
      shader.setFloat(7, hovered ? 1.0 : 0.0);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
      return;
    }

    // Fallback painter (e.g. headless widget tests or before shader asset loads).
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

    if (pos != null && sheenColor.a > 0 && isActive) {
      final sheenRadius = (size.shortestSide * 0.95).clamp(72.0, 180.0);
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
  bool shouldRepaint(covariant _MacLiquidGlassOpticalPainter oldDelegate) {
    return oldDelegate.program != program ||
        oldDelegate.radius != radius ||
        oldDelegate.isDark != isDark ||
        oldDelegate.isActive != isActive ||
        oldDelegate.hovered != hovered ||
        oldDelegate.rimPeak != rimPeak ||
        oldDelegate.rimEdge != rimEdge ||
        oldDelegate.sheenColor != sheenColor;
  }
}

/// Smooth top fade mask (Scroll Edge Effect) so scrollable content glides cleanly
/// beneath floating Liquid Glass toolbars without a hard clipping line.
class MacScrollEdgeEffect extends StatelessWidget {
  const MacScrollEdgeEffect({
    super.key,
    required this.child,
    this.topFadeHeight = 28.0,
    this.enabled = true,
  });

  final Widget child;
  final double topFadeHeight;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final h = bounds.height <= 0 ? 1.0 : bounds.height;
        final stop1 = (topFadeHeight * 0.45 / h).clamp(0.0, 0.2);
        final stop2 = (topFadeHeight / h).clamp(stop1 + 0.001, 0.25);
        return ui.Gradient.linear(
          Offset.zero,
          Offset(0, bounds.height),
          const [
            Color(0x00000000),
            Color(0x55000000),
            Color(0xFF000000),
            Color(0xFF000000),
          ],
          [0.0, stop1, stop2, 1.0],
        );
      },
      child: child,
    );
  }
}

/// Apple macOS 26 Tahoe Liquid Glass Transparent Lens Switch.
///
/// Features a translucent glass track and an elongated pill thumb that supports
/// both click and horizontal drag, blooming into a crystal-clear transparent
/// optical glass lens (`BackdropFilter` + specular top/bottom rim + soft edge
/// frost) on press, drag, or toggle so the colored track shines straight through!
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

class _MacGlassToggleState extends State<MacGlassToggle>
    with TickerProviderStateMixin {
  static const double _trackWidth = 46;
  static const double _trackHeight = 24;
  static const double _thumbRestWidth = 26;
  static const double _thumbRestHeight = 18;
  static const double _thumbLensWidth = 34;
  static const double _thumbLensHeight = 26;
  static const double _trackPadding = 3;

  late final AnimationController _posController = AnimationController(
    vsync: this,
    value: widget.value ? 1.0 : 0.0,
    duration: const Duration(milliseconds: 240),
  );

  late final AnimationController _lensController = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 160),
    reverseDuration: const Duration(milliseconds: 230),
  );

  bool _dragging = false;
  bool _crossedHalf = false;

  bool get _enabled => !widget.disabled && widget.onChanged != null;

  @override
  void didUpdateWidget(covariant MacGlassToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_dragging) {
      _posController.animateTo(
        widget.value ? 1.0 : 0.0,
        curve: Curves.easeOutBack,
      );
    }
  }

  @override
  void dispose() {
    _posController.dispose();
    _lensController.dispose();
    super.dispose();
  }

  void _triggerTapToggle() {
    if (!_enabled) return;
    HapticFeedback.selectionClick();
    _lensController.forward().then((_) {
      if (mounted && !_dragging) {
        _lensController.reverse();
      }
    });
    widget.onChanged!(!widget.value);
  }

  void _handleDragStart(DragStartDetails _) {
    if (!_enabled) return;
    _dragging = true;
    _crossedHalf = _posController.value >= 0.5;
    _lensController.forward();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_enabled || !_dragging) return;
    const travel = _trackWidth - _thumbRestWidth - _trackPadding * 2;
    final next = (_posController.value + details.delta.dx / travel).clamp(
      0.0,
      1.0,
    );
    _posController.value = next;
    final overHalf = next >= 0.5;
    if (overHalf != _crossedHalf) {
      _crossedHalf = overHalf;
      HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_enabled || !_dragging) return;
    _dragging = false;
    _lensController.reverse();
    final vx = details.primaryVelocity ?? 0;
    final nextValue = vx.abs() > 120 ? vx > 0 : _posController.value >= 0.5;
    _posController.animateTo(
      nextValue ? 1.0 : 0.0,
      curve: Curves.easeOutBack,
    );
    if (nextValue != widget.value) {
      widget.onChanged!(nextValue);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _lensController.reverse();
    _posController.animateTo(
      widget.value ? 1.0 : 0.0,
      curve: Curves.easeOutBack,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final reduced = MacWindowVisualState.reduceTransparency.value;
    final active = widget.activeColor ?? const Color(0xFF34C759);
    final offTrack = tokens.isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0x280F172A);

    return MouseRegion(
      cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: Opacity(
        opacity: _enabled ? 1.0 : 0.45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => _lensController.forward() : null,
          onTapCancel: _enabled
              ? () {
                  if (!_dragging) _lensController.reverse();
                }
              : null,
          onTap: _triggerTapToggle,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: SizedBox(
            width: _trackWidth + 6,
            height: _thumbLensHeight + 2,
            child: AnimatedBuilder(
              animation: Listenable.merge([_posController, _lensController]),
              builder: (context, _) {
                final pos = _posController.value.clamp(0.0, 1.0);
                final lens = reduced
                    ? 0.0
                    : Curves.easeOutCubic.transform(_lensController.value);
                final trackColor = Color.lerp(offTrack, active, pos)!;

                final thumbW = ui.lerpDouble(
                  _thumbRestWidth,
                  _thumbLensWidth,
                  lens,
                )!;
                final thumbH = ui.lerpDouble(
                  _thumbRestHeight,
                  _thumbLensHeight,
                  lens,
                )!;

                const minCenterX = 3.0 + _trackPadding + _thumbRestWidth / 2;
                const maxCenterX =
                    3.0 + _trackWidth - _trackPadding - _thumbRestWidth / 2;
                final centerX = ui.lerpDouble(minCenterX, maxCenterX, pos)!;
                const centerY = (_thumbLensHeight + 2) / 2;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Translucent Liquid Glass Track
                    Positioned(
                      left: 3,
                      top: centerY - _trackHeight / 2,
                      width: _trackWidth,
                      height: _trackHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: trackColor,
                          borderRadius: BorderRadius.circular(_trackHeight / 2),
                          border: Border.all(
                            color: pos > 0.5
                                ? Colors.white.withValues(alpha: 0.28)
                                : tokens.hairlineBorder,
                            width: 0.75,
                          ),
                          boxShadow: pos > 0.5
                              ? [
                                  BoxShadow(
                                    color: active.withValues(alpha: 0.34),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                    // Crystal-Clear Liquid Glass Lens Thumb
                    Positioned(
                      left: centerX - thumbW / 2,
                      top: centerY - thumbH / 2,
                      width: thumbW,
                      height: thumbH,
                      child: _MacLiquidSwitchThumb(
                        lens: lens,
                        isDark: tokens.isDark,
                        width: thumbW,
                        height: thumbH,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MacLiquidSwitchThumb extends StatelessWidget {
  const _MacLiquidSwitchThumb({
    required this.lens,
    required this.isDark,
    required this.width,
    required this.height,
  });

  final double lens;
  final bool isDark;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = height / 2;
    // Rest: lustrous translucent-edge pearl pill (0.94); Pressed/Dragging:
    // crystal-clear optical glass lens (0.14) letting the track refract through!
    final centerAlpha = ui.lerpDouble(0.95, isDark ? 0.14 : 0.16, lens)!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: (isDark ? 0.44 : 0.20) + 0.12 * lens,
            ),
            blurRadius: ui.lerpDouble(4, 12, lens)!,
            offset: Offset(0, ui.lerpDouble(1.2, 3.5, lens)!),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: lens > 0.02
            ? BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: 1.6 * lens,
                  sigmaY: 1.6 * lens,
                ),
                child: CustomPaint(
                  size: Size(width, height),
                  painter: _MacLiquidLensThumbPainter(
                    lens: lens,
                    centerAlpha: centerAlpha,
                    isDark: isDark,
                  ),
                ),
              )
            : CustomPaint(
                size: Size(width, height),
                painter: _MacLiquidLensThumbPainter(
                  lens: lens,
                  centerAlpha: centerAlpha,
                  isDark: isDark,
                ),
              ),
      ),
    );
  }
}

class _MacLiquidLensThumbPainter extends CustomPainter {
  const _MacLiquidLensThumbPainter({
    required this.lens,
    required this.centerAlpha,
    required this.isDark,
  });

  final double lens;
  final double centerAlpha;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );

    final baseColor = isDark ? const Color(0xFFF6F7FB) : Colors.white;
    canvas.drawRRect(
      rrect,
      Paint()..color = baseColor.withValues(alpha: centerAlpha),
    );

    // Subtle specular glass rim always present, blooming brightly on lens press
    final rimAlpha = ui.lerpDouble(0.32, 0.96, lens)!;
    if (lens > 0.02) {
      final edgeFrost = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * lens
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            Colors.white.withValues(alpha: (isDark ? 0.56 : 0.76) * lens),
            Colors.white.withValues(alpha: 0.14 * lens),
            Colors.white.withValues(alpha: (isDark ? 0.44 : 0.66) * lens),
          ],
          const [0.0, 0.5, 1.0],
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
      canvas.drawRRect(rrect.deflate(1.4), edgeFrost);
    }

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ui.lerpDouble(0.85, 1.65, lens)!
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width * 0.35, size.height),
        [
          Colors.white.withValues(alpha: rimAlpha),
          const Color(0xFFBAE6FD).withValues(alpha: rimAlpha * 0.48),
          const Color(0xFFC4B5FD).withValues(alpha: rimAlpha * 0.78),
        ],
        const [0.0, 0.48, 1.0],
      );
    canvas.drawRRect(rrect.deflate(0.7), rimPaint);

    // Top inner specular highlight pill
    final highlightRect = Rect.fromLTWH(
      size.height * 0.32,
      2.0,
      size.width - size.height * 0.64,
      1.8,
    );
    if (highlightRect.width > 4) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(highlightRect, const Radius.circular(2)),
        Paint()
          ..color = Colors.white.withValues(
            alpha: ui.lerpDouble(0.28, 0.62, lens)!,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MacLiquidLensThumbPainter oldDelegate) =>
      oldDelegate.lens != lens ||
      oldDelegate.centerAlpha != centerAlpha ||
      oldDelegate.isDark != isDark;
}

/// Concaved glass segmented control with spring-sliding specular Liquid Glass thumb.
class MacGlassSegmentedControl<T> extends StatelessWidget {
  const MacGlassSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.height = 34,
    this.pillShape = false,
  });

  final List<T> items;
  final T selected;
  final String Function(T item) labelBuilder;
  final ValueChanged<T> onSelected;
  final double height;
  final bool pillShape;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final selectedIndex = items.indexOf(selected).clamp(0, items.length - 1);
    final outerRadius = pillShape ? MacGlassRadii.pill : MacGlassRadii.nav;
    final thumbRadius = pillShape ? MacGlassRadii.pill : MacGlassRadii.chip;

    return Container(
      height: height,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: tokens.sunkenWell,
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(color: tokens.sunkenBorder, width: 0.75),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = items.isEmpty ? 1 : items.length;
          final slotWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              // Spring physics sliding Liquid Glass thumb
              AnimatedPositioned(
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutBack,
                left: selectedIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(thumbRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: tokens.isDark
                          ? [
                              Colors.white.withValues(alpha: 0.30),
                              Colors.white.withValues(alpha: 0.12),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.78),
                              Colors.white.withValues(alpha: 0.44),
                            ],
                    ),
                    border: Border.all(
                      color: tokens.isDark
                          ? Colors.white.withValues(alpha: 0.36)
                          : Colors.white.withValues(alpha: 0.85),
                      width: 0.85,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: tokens.isDark ? 0.30 : 0.09,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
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

/// Compact macOS 26 Tahoe Liquid Glass capsule pill (Live Status Pill, ⌘K,
/// toolbar buttons, and speedtest pill) with jelly spring press & specular rim.
class MacGlassPill extends StatefulWidget {
  const MacGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.accentTint,
    this.useBackdrop = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? accentTint;
  final bool useBackdrop;

  @override
  State<MacGlassPill> createState() => _MacGlassPillState();
}

class _MacGlassPillState extends State<MacGlassPill> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = MacGlassTokens.of(context);
    final reduced = MacWindowVisualState.reduceTransparency.value;
    final baseTop = tokens.isDark
        ? Colors.white.withValues(alpha: _hovered ? 0.28 : 0.19)
        : Colors.white.withValues(alpha: _hovered ? 0.64 : 0.46);
    final baseBottom = tokens.isDark
        ? Colors.white.withValues(alpha: _hovered ? 0.14 : 0.07)
        : Colors.white.withValues(alpha: _hovered ? 0.36 : 0.20);
    final fillTop = widget.accentTint != null
        ? Color.alphaBlend(widget.accentTint!.withValues(alpha: 0.18), baseTop)
        : baseTop;
    final fillBottom = widget.accentTint != null
        ? Color.alphaBlend(
            widget.accentTint!.withValues(alpha: 0.10),
            baseBottom,
          )
        : baseBottom;

    Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: widget.padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [fillTop, fillBottom],
        ),
        borderRadius: BorderRadius.circular(MacGlassRadii.pill),
        border: Border.all(
          color: widget.accentTint != null
              ? widget.accentTint!.withValues(alpha: 0.44)
              : tokens.hairlineBorder,
          width: 0.85,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.contactShadow,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: widget.child,
    );

    if (widget.useBackdrop && !reduced) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(MacGlassRadii.pill),
        child: BackdropFilter.grouped(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: content,
        ),
      );
    }

    if (widget.onTap != null) {
      content = AnimatedScale(
        scale: _pressed ? 0.955 : 1.0,
        duration: Duration(milliseconds: _pressed ? 85 : 210),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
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
            child: content,
          ),
        ),
      );
    }

    return content;
  }
}
