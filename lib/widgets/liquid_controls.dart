import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Underdamped spring tuned to match the iOS 26 / glass-kit liquid-glass
/// tactile response: snappy acceleration with a soft, controlled settle.
const _kLiquidSpring = SpringDescription(
  mass: 1.0,
  stiffness: 420.0,
  damping: 29.0,
);

/// A Liquid-Glass sliding toggle switch supporting both click and horizontal
/// drag gestures.
///
/// At rest, the knob is an opaque white capsule; when pressed, dragged, or
/// gliding between states, it inflates slightly past the track bounds and
/// morphs into a crystal-clear translucent optical glass lens with a bright
/// Fresnel specular rim so the active accent track shines through its center.
class LiquidGlassSwitch extends StatefulWidget {
  const LiquidGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.compact = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final bool compact;

  @override
  State<LiquidGlassSwitch> createState() => _LiquidGlassSwitchState();
}

class _LiquidGlassSwitchState extends State<LiquidGlassSwitch>
    with TickerProviderStateMixin {
  double get _trackWidth => widget.compact ? 44 : 52;
  double get _trackHeight => widget.compact ? 24 : 28;
  double get _thumbRestWidth => widget.compact ? 24 : 29;
  double get _thumbRestHeight => widget.compact ? 18 : 22;
  double get _thumbLensWidth => widget.compact ? 33 : 40;
  double get _thumbLensHeight => widget.compact ? 26 : 31;
  double get _trackPadding => 3;

  late final AnimationController _posController = AnimationController.unbounded(
    vsync: this,
    value: widget.value ? 1.0 : 0.0,
  );

  late final AnimationController _lensController = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 150),
    reverseDuration: const Duration(milliseconds: 220),
  );

  bool _dragging = false;
  bool _crossedHalf = false;

  bool get _enabled => widget.onChanged != null;

  @override
  void didUpdateWidget(covariant LiquidGlassSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_dragging) {
      _springTo(widget.value ? 1.0 : 0.0);
    }
  }

  @override
  void dispose() {
    _posController.dispose();
    _lensController.dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0}) {
    final simulation = SpringSimulation(
      _kLiquidSpring,
      _posController.value,
      target,
      velocity,
    );
    _posController.animateWith(simulation);
  }

  void _triggerTapToggle() {
    if (!_enabled) {
      return;
    }
    HapticFeedback.selectionClick();
    _lensController.forward().then((_) {
      if (mounted && !_dragging) {
        _lensController.reverse();
      }
    });
    widget.onChanged!(!widget.value);
  }

  void _handleDragStart(DragStartDetails _) {
    if (!_enabled) {
      return;
    }
    _dragging = true;
    _crossedHalf = _posController.value >= 0.5;
    _posController.stop();
    _lensController.forward();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_enabled || !_dragging) {
      return;
    }
    final travel = _trackWidth - _thumbRestWidth - _trackPadding * 2;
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
    if (!_enabled || !_dragging) {
      return;
    }
    _dragging = false;
    _lensController.reverse();
    final vx = details.primaryVelocity ?? 0;
    final nextValue = vx.abs() > 110 ? vx > 0 : _posController.value >= 0.5;
    final travel = _trackWidth - _thumbRestWidth - _trackPadding * 2;
    final normalizedVelocity = (vx / travel).clamp(-8.0, 8.0);
    _springTo(nextValue ? 1.0 : 0.0, velocity: normalizedVelocity);
    if (nextValue != widget.value) {
      widget.onChanged!(nextValue);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) {
      return;
    }
    _dragging = false;
    _lensController.reverse();
    _springTo(widget.value ? 1.0 : 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final onTrackColor =
        widget.activeColor ?? Theme.of(context).colorScheme.primary;
    final offTrackColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFE3E5EC);

    final totalWidth = _trackWidth + 8;
    final totalHeight = _thumbLensHeight + 2;

    return MouseRegion(
      cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: Opacity(
        opacity: _enabled ? 1.0 : 0.48,
        child: Semantics(
          toggled: widget.value,
          enabled: _enabled,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _enabled ? (_) => _lensController.forward() : null,
            onTapCancel: _enabled
                ? () {
                    if (!_dragging) {
                      _lensController.reverse();
                    }
                  }
                : null,
            onTap: _triggerTapToggle,
            onHorizontalDragStart: _handleDragStart,
            onHorizontalDragUpdate: _handleDragUpdate,
            onHorizontalDragEnd: _handleDragEnd,
            onHorizontalDragCancel: _handleDragCancel,
            child: SizedBox(
              width: totalWidth,
              height: totalHeight,
              child: AnimatedBuilder(
                animation: Listenable.merge([_posController, _lensController]),
                builder: (context, _) {
                  final rawPos = _posController.value;
                  final colorT = rawPos.clamp(0.0, 1.0);
                  final velocityStretch =
                      (_posController.velocity.abs() * 0.045).clamp(0.0, 0.22);
                  final lens =
                      (Curves.easeOutCubic.transform(_lensController.value) +
                              velocityStretch)
                          .clamp(0.0, 1.0);

                  final trackColor = Color.lerp(
                    offTrackColor,
                    onTrackColor,
                    colorT,
                  )!;

                  final thumbW =
                      ui.lerpDouble(_thumbRestWidth, _thumbLensWidth, lens)! +
                      velocityStretch * 8;
                  final thumbH = ui.lerpDouble(
                    _thumbRestHeight,
                    _thumbLensHeight,
                    lens,
                  )!;

                  final minCenterX = 4.0 + _trackPadding + _thumbRestWidth / 2;
                  final maxCenterX =
                      4.0 + _trackWidth - _trackPadding - _thumbRestWidth / 2;
                  final centerX = ui.lerpDouble(
                    minCenterX,
                    maxCenterX,
                    rawPos.clamp(-0.08, 1.08),
                  )!;
                  final centerY = totalHeight / 2;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 4,
                        top: centerY - _trackHeight / 2,
                        width: _trackWidth,
                        height: _trackHeight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: trackColor,
                            borderRadius: BorderRadius.circular(
                              _trackHeight / 2,
                            ),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : Colors.black.withValues(alpha: 0.05),
                              width: 0.7,
                            ),
                            boxShadow: [
                              if (colorT > 0.15)
                                BoxShadow(
                                  color: onTrackColor.withValues(
                                    alpha: (isDark ? 0.30 : 0.22) * colorT,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: centerX - thumbW / 2,
                        top: centerY - thumbH / 2,
                        width: thumbW,
                        height: thumbH,
                        child: _LiquidGlassCapsule(
                          lens: lens,
                          isDark: isDark,
                          accentColor: onTrackColor,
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
      ),
    );
  }
}

/// Option descriptor for [LiquidSlidingSegment].
class LiquidSegmentItem<T> {
  const LiquidSegmentItem({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Spring-driven Liquid Glass segmented control supporting both click and
/// horizontal drag scrubbing across options.
///
/// Combines the crisp sliding elevated pill (`List | Board | Timeline`) with
/// the translucent refractive droplet bloom (`Home | Saved | Trips | Alerts`)
/// during drag or fast transitions, tinting the active icon and text with the
/// global accent color.
class LiquidSlidingSegment<T> extends StatefulWidget {
  const LiquidSlidingSegment({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.height = 36,
    this.expand = false,
    this.accentColor,
    this.trackColor,
  }) : assert(items.length >= 2);

  final T value;
  final List<LiquidSegmentItem<T>> items;
  final ValueChanged<T>? onChanged;
  final double height;
  final bool expand;
  final Color? accentColor;
  final Color? trackColor;

  @override
  State<LiquidSlidingSegment<T>> createState() =>
      _LiquidSlidingSegmentState<T>();
}

class _LiquidSlidingSegmentState<T> extends State<LiquidSlidingSegment<T>>
    with TickerProviderStateMixin {
  late final AnimationController _indexController =
      AnimationController.unbounded(
        vsync: this,
        value: _currentIndex.toDouble(),
      );

  late final AnimationController _lensController = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 145),
    reverseDuration: const Duration(milliseconds: 220),
  );

  bool _dragging = false;
  int _dragTargetIndex = 0;

  bool get _enabled => widget.onChanged != null;

  int get _currentIndex {
    final idx = widget.items.indexWhere((item) => item.value == widget.value);
    return idx < 0 ? 0 : idx;
  }

  @override
  void didUpdateWidget(covariant LiquidSlidingSegment<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _currentIndex.toDouble();
    if (!_dragging && (_indexController.value - target).abs() > 0.001) {
      _springTo(target);
    }
  }

  @override
  void dispose() {
    _indexController.dispose();
    _lensController.dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0}) {
    final simulation = SpringSimulation(
      _kLiquidSpring,
      _indexController.value,
      target,
      velocity,
    );
    _indexController.animateWith(simulation);
  }

  void _selectIndex(int index) {
    if (!_enabled) {
      return;
    }
    final clamped = index.clamp(0, widget.items.length - 1);
    final nextValue = widget.items[clamped].value;
    HapticFeedback.selectionClick();
    _lensController.forward().then((_) {
      if (mounted && !_dragging) {
        _lensController.reverse();
      }
    });
    _springTo(clamped.toDouble());
    if (nextValue != widget.value) {
      widget.onChanged!(nextValue);
    }
  }

  void _handleDragStart(DragStartDetails details, double trackWidth) {
    if (!_enabled || trackWidth <= 0) {
      return;
    }
    _dragging = true;
    _dragTargetIndex = _currentIndex;
    _indexController.stop();
    _lensController.forward();
  }

  void _handleDragUpdate(DragUpdateDetails details, double trackWidth) {
    if (!_enabled || !_dragging || trackWidth <= 0) {
      return;
    }
    final count = widget.items.length;
    final segWidth = trackWidth / count;
    final next = (_indexController.value + details.delta.dx / segWidth).clamp(
      0.0,
      (count - 1).toDouble(),
    );
    _indexController.value = next;
    final rounded = next.round().clamp(0, count - 1);
    if (rounded != _dragTargetIndex) {
      _dragTargetIndex = rounded;
      HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details, double trackWidth) {
    if (!_enabled || !_dragging) {
      return;
    }
    _dragging = false;
    _lensController.reverse();
    final count = widget.items.length;
    final segWidth = trackWidth > 0 ? trackWidth / count : 80.0;
    final vx = details.primaryVelocity ?? 0;
    int target = _indexController.value.round();
    if (vx.abs() > 260) {
      target = (target + (vx > 0 ? 1 : -1)).clamp(0, count - 1);
    } else {
      target = target.clamp(0, count - 1);
    }
    final normalizedVelocity = (vx / segWidth).clamp(-8.0, 8.0);
    _springTo(target.toDouble(), velocity: normalizedVelocity);
    final nextValue = widget.items[target].value;
    if (nextValue != widget.value) {
      widget.onChanged!(nextValue);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) {
      return;
    }
    _dragging = false;
    _lensController.reverse();
    _springTo(_currentIndex.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = widget.accentColor ?? Theme.of(context).colorScheme.primary;
    final trackBg =
        widget.trackColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.06)
            : const Color(0xFFF1F2F6));
    final inactiveText = isDark
        ? const Color(0xFFB4B6C0)
        : const Color(0xFF5A5E6B);
    final count = widget.items.length;
    const inset = 3.0;

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final hasFiniteWidth = constraints.maxWidth.isFinite;
        final totalWidth = hasFiniteWidth
            ? constraints.maxWidth
            : (count * 92.0);
        final innerWidth = (totalWidth - inset * 2).clamp(1.0, double.infinity);
        final segWidth = innerWidth / count;

        return MouseRegion(
          cursor: _enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: Opacity(
            opacity: _enabled ? 1.0 : 0.5,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => _handleDragStart(d, innerWidth),
              onHorizontalDragUpdate: (d) => _handleDragUpdate(d, innerWidth),
              onHorizontalDragEnd: (d) => _handleDragEnd(d, innerWidth),
              onHorizontalDragCancel: _handleDragCancel,
              child: Container(
                height: widget.height,
                width: hasFiniteWidth ? null : totalWidth,
                padding: const EdgeInsets.all(inset),
                decoration: BoxDecoration(
                  color: trackBg,
                  borderRadius: BorderRadius.circular(widget.height / 2),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                    width: 0.8,
                  ),
                ),
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _indexController,
                    _lensController,
                  ]),
                  builder: (context, _) {
                    final rawIdx = _indexController.value.clamp(
                      -0.06,
                      count - 1 + 0.06,
                    );
                    final velocityStretch =
                        (_indexController.velocity.abs() * 0.05).clamp(
                          0.0,
                          0.26,
                        );
                    final lens =
                        (Curves.easeOutCubic.transform(_lensController.value) +
                                velocityStretch)
                            .clamp(0.0, 1.0);
                    final restH = widget.height - inset * 2;
                    final pillH = restH + lens * 4.5;
                    final pillW = segWidth * (1.0 + lens * 0.08 + velocityStretch * 0.14);
                    final centerX = (rawIdx + 0.5) * segWidth;
                    final clampedLeft = (centerX - pillW / 2).clamp(
                      -3.0,
                      innerWidth - pillW + 3.0,
                    );
                    final activeIdx = rawIdx.round().clamp(0, count - 1);

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Sliding liquid-glass pill
                        Positioned(
                          left: clampedLeft,
                          top: (restH - pillH) / 2,
                          width: pillW,
                          height: pillH,
                          child: _LiquidGlassCapsule(
                            lens: lens,
                            isDark: isDark,
                            accentColor: accent,
                            width: pillW,
                            height: pillH,
                            restSurface: isDark
                                ? const Color(0xFF2B2D38)
                                : Colors.white,
                          ),
                        ),
                        // Interactive segment items
                        Row(
                          children: [
                            for (var i = 0; i < count; i++)
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _selectIndex(i),
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (widget.items[i].icon != null) ...[
                                            Icon(
                                              widget.items[i].icon,
                                              size: 14,
                                              color: i == activeIdx
                                                  ? accent
                                                  : inactiveText,
                                            ),
                                            const SizedBox(width: 5),
                                          ],
                                          Flexible(
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              style: DefaultTextStyle.of(context)
                                                  .style
                                                  .copyWith(
                                                    fontSize: 12,
                                                    decoration:
                                                        TextDecoration.none,
                                                    fontWeight: i == activeIdx
                                                        ? FontWeight.w600
                                                        : FontWeight.w500,
                                                    color: i == activeIdx
                                                        ? accent
                                                        : inactiveText,
                                                  ),
                                              child: Text(
                                                widget.items[i].label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                        ],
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
              ),
            ),
          ),
        );
      },
    );

    if (widget.expand) {
      return SizedBox(width: double.infinity, child: content);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: count * 98.0),
      child: content,
    );
  }
}

class _LiquidGlassCapsule extends StatelessWidget {
  const _LiquidGlassCapsule({
    required this.lens,
    required this.isDark,
    required this.accentColor,
    required this.width,
    required this.height,
    this.restSurface,
  });

  final double lens;
  final bool isDark;
  final Color accentColor;
  final double width;
  final double height;
  final Color? restSurface;

  @override
  Widget build(BuildContext context) {
    final radius = height / 2;
    final centerAlpha = ui.lerpDouble(1.0, isDark ? 0.16 : 0.18, lens)!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.36 + 0.18 * lens)
                : const Color(0xFF151822)
                      .withValues(alpha: 0.11 + 0.08 * lens),
            blurRadius: ui.lerpDouble(6, 15, lens)!,
            offset: Offset(0, ui.lerpDouble(1.5, 4, lens)!),
          ),
          if (lens > 0.05)
            BoxShadow(
              color: accentColor.withValues(alpha: 0.16 * lens),
              blurRadius: 12 * lens,
              offset: Offset.zero,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: 2.2 * lens,
            sigmaY: 2.2 * lens,
          ),
          child: CustomPaint(
            size: Size(width, height),
            painter: _LiquidGlassCapsulePainter(
              lens: lens,
              centerAlpha: centerAlpha,
              isDark: isDark,
              baseColor:
                  restSurface ?? (isDark ? const Color(0xFFF6F6FA) : Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassCapsulePainter extends CustomPainter {
  const _LiquidGlassCapsulePainter({
    required this.lens,
    required this.centerAlpha,
    required this.isDark,
    required this.baseColor,
  });

  final double lens;
  final double centerAlpha;
  final bool isDark;
  final Color baseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );

    canvas.drawRRect(
      rrect,
      Paint()..color = baseColor.withValues(alpha: centerAlpha),
    );

    if (lens > 0.02) {
      // Curved glass inner frost
      final edgeFrost = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8 * lens
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            Colors.white.withValues(alpha: (isDark ? 0.45 : 0.72) * lens),
            Colors.white.withValues(alpha: (isDark ? 0.12 : 0.20) * lens),
            Colors.white.withValues(alpha: (isDark ? 0.38 : 0.62) * lens),
          ],
          const [0.0, 0.5, 1.0],
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.3);
      canvas.drawRRect(rrect.deflate(1.5), edgeFrost);

      // Fresnel specular rim border
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            Colors.white.withValues(alpha: 0.94 * lens),
            Colors.white.withValues(alpha: 0.30 * lens),
            Colors.white.withValues(alpha: 0.84 * lens),
          ],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRRect(rrect.deflate(0.7), rimPaint);

      // Top inner glass specular highlight bar
      final highlightRect = Rect.fromLTWH(
        size.height * 0.32,
        2.2,
        size.width - size.height * 0.64,
        2.0,
      );
      if (highlightRect.width > 4) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(highlightRect, const Radius.circular(2)),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.52 * lens)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1),
        );
      }
    } else {
      // Crisp rest-state hairline edge
      canvas.drawRRect(
        rrect.deflate(0.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.04),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassCapsulePainter oldDelegate) =>
      oldDelegate.lens != lens ||
      oldDelegate.centerAlpha != centerAlpha ||
      oldDelegate.isDark != isDark ||
      oldDelegate.baseColor != baseColor;
}

/// Tab descriptor for [LiquidGlassTabBar] and [LiquidGlassTopNavBar].
class LiquidNavTabItem {
  const LiquidNavTabItem({
    required this.icon,
    required this.label,
  });

  final Widget icon;
  final String label;
}

/// Floating iOS 26 / glass-kit Liquid Glass pill tab bar for compact/narrow
/// windows (`Home | Saved | Trips | Alerts` style).
///
/// Supports both tap selection and horizontal drag scrubbing: while gliding or
/// being dragged, the indicator expands past the capsule edges and transforms
/// into a crystal-clear refractive glass droplet with a bright Fresnel rim.
class LiquidGlassTabBar extends StatefulWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  }) : assert(items.length >= 2);

  final List<LiquidNavTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  State<LiquidGlassTabBar> createState() => _LiquidGlassTabBarState();
}

class _LiquidGlassTabBarState extends State<LiquidGlassTabBar>
    with TickerProviderStateMixin {
  late final AnimationController _indexController =
      AnimationController.unbounded(
        vsync: this,
        value: widget.currentIndex.toDouble(),
      );

  late final AnimationController _lensController = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 145),
    reverseDuration: const Duration(milliseconds: 240),
  );

  bool _dragging = false;
  int _dragHoverIndex = 0;

  @override
  void didUpdateWidget(covariant LiquidGlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final clamped = widget.currentIndex
        .clamp(0, widget.items.length - 1)
        .toDouble();
    if (!_dragging && (_indexController.value - clamped).abs() > 0.001) {
      _springTo(clamped);
    }
  }

  @override
  void dispose() {
    _indexController.dispose();
    _lensController.dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0}) {
    _indexController.animateWith(
      SpringSimulation(
        _kLiquidSpring,
        _indexController.value,
        target,
        velocity,
      ),
    );
  }

  void _select(int index) {
    final target = index.clamp(0, widget.items.length - 1);
    HapticFeedback.selectionClick();
    _lensController.forward().then((_) {
      if (mounted && !_dragging) {
        _lensController.reverse();
      }
    });
    _springTo(target.toDouble());
    if (target != widget.currentIndex) {
      widget.onSelected(target);
    }
  }

  void _onDragStart(DragStartDetails _, double innerWidth) {
    if (innerWidth <= 0) return;
    _dragging = true;
    _dragHoverIndex = widget.currentIndex;
    _indexController.stop();
    _lensController.forward();
  }

  void _onDragUpdate(DragUpdateDetails details, double innerWidth) {
    if (!_dragging || innerWidth <= 0) return;
    final count = widget.items.length;
    final segW = innerWidth / count;
    final next = (_indexController.value + details.delta.dx / segW).clamp(
      0.0,
      (count - 1).toDouble(),
    );
    _indexController.value = next;
    final rounded = next.round().clamp(0, count - 1);
    if (rounded != _dragHoverIndex) {
      _dragHoverIndex = rounded;
      HapticFeedback.selectionClick();
    }
  }

  void _onDragEnd(DragEndDetails details, double innerWidth) {
    if (!_dragging) return;
    _dragging = false;
    _lensController.reverse();
    final count = widget.items.length;
    final segW = innerWidth > 0 ? innerWidth / count : 64.0;
    final vx = details.primaryVelocity ?? 0;
    var target = _indexController.value.round();
    if (vx.abs() > 260) {
      target = (target + (vx > 0 ? 1 : -1)).clamp(0, count - 1);
    } else {
      target = target.clamp(0, count - 1);
    }
    _springTo(target.toDouble(), velocity: (vx / segW).clamp(-8.0, 8.0));
    if (target != widget.currentIndex) {
      widget.onSelected(target);
    }
  }

  void _onDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _lensController.reverse();
    _springTo(widget.currentIndex.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final inactiveColor = isDark
        ? const Color(0xFFB8BCC8)
        : const Color(0xFF474C59);
    const barHeight = 62.0;
    const inset = 5.0;
    final count = widget.items.length;

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalWidth = constraints.maxWidth;
              final innerWidth = (totalWidth - inset * 2).clamp(
                1.0,
                double.infinity,
              );
              final segWidth = innerWidth / count;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _onDragStart(d, innerWidth),
                onHorizontalDragUpdate: (d) => _onDragUpdate(d, innerWidth),
                onHorizontalDragEnd: (d) => _onDragEnd(d, innerWidth),
                onHorizontalDragCancel: _onDragCancel,
                child: SizedBox(
                  height: barHeight,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _indexController,
                      _lensController,
                    ]),
                    builder: (context, _) {
                      final rawIdx = _indexController.value.clamp(
                        -0.08,
                        count - 1 + 0.08,
                      );
                      final velocityStretch =
                          (_indexController.velocity.abs() * 0.055).clamp(
                            0.0,
                            0.28,
                          );
                      final lens =
                          (Curves.easeOutCubic.transform(
                                    _lensController.value,
                                  ) +
                                  velocityStretch)
                              .clamp(0.0, 1.0);
                      const restH = barHeight - inset * 2;
                      final dropletH = restH + lens * 10.0;
                      final dropletW =
                          segWidth * (1.0 + lens * 0.14 + velocityStretch * 0.18);
                      final centerX = inset + (rawIdx + 0.5) * segWidth;
                      final dropletLeft = (centerX - dropletW / 2).clamp(
                        inset - 6.0,
                        totalWidth - inset - dropletW + 6.0,
                      );
                      final activeIdx = rawIdx.round().clamp(0, count - 1);

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Frosted translucent outer Liquid Glass capsule
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  barHeight / 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.42 : 0.10,
                                    ),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                  BoxShadow(
                                    color: accent.withValues(
                                      alpha: isDark ? 0.12 : 0.07,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  barHeight / 2,
                                ),
                                child: BackdropFilter(
                                  filter: ui.ImageFilter.blur(
                                    sigmaX: 22,
                                    sigmaY: 22,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(
                                              0xFF1A1D28,
                                            ).withValues(alpha: 0.78)
                                          : Colors.white.withValues(
                                              alpha: 0.76,
                                            ),
                                      borderRadius: BorderRadius.circular(
                                        barHeight / 2,
                                      ),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.16,
                                              )
                                            : Colors.white.withValues(
                                                alpha: 0.92,
                                              ),
                                        width: 1.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Refractive sliding Liquid Glass droplet indicator
                          Positioned(
                            left: dropletLeft,
                            top: (barHeight - dropletH) / 2,
                            width: dropletW,
                            height: dropletH,
                            child: _LiquidGlassCapsule(
                              lens: lens,
                              isDark: isDark,
                              accentColor: accent,
                              width: dropletW,
                              height: dropletH,
                              restSurface: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                          // Interactive tab items
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.all(inset),
                              child: Row(
                                children: [
                                  for (var i = 0; i < count; i++)
                                    Expanded(
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _select(i),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              IconTheme(
                                                data: IconThemeData(
                                                  size: 20,
                                                  color: i == activeIdx
                                                      ? accent
                                                      : inactiveColor,
                                                ),
                                                child: widget.items[i].icon,
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                widget.items[i].label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: DefaultTextStyle.of(
                                                  context,
                                                ).style.copyWith(
                                                  fontSize: 10.5,
                                                  decoration:
                                                      TextDecoration.none,
                                                  fontWeight: i == activeIdx
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                  color: i == activeIdx
                                                      ? accent
                                                      : inactiveColor,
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
                          ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

/// Horizontal Liquid Glass sliding top navigation pill bar for unmaximized
/// desktop windows (`List | Board | Timeline` + glass droplet physics).
class LiquidGlassTopNavBar extends StatefulWidget {
  const LiquidGlassTopNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  }) : assert(items.length >= 2);

  final List<LiquidNavTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  State<LiquidGlassTopNavBar> createState() => _LiquidGlassTopNavBarState();
}

class _LiquidGlassTopNavBarState extends State<LiquidGlassTopNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _indexController =
      AnimationController.unbounded(
        vsync: this,
        value: widget.currentIndex.toDouble(),
      );

  late final AnimationController _lensController = AnimationController(
    vsync: this,
    value: 0.0,
    duration: const Duration(milliseconds: 140),
    reverseDuration: const Duration(milliseconds: 220),
  );

  bool _dragging = false;
  int _dragIndex = 0;

  @override
  void didUpdateWidget(covariant LiquidGlassTopNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final clamped = widget.currentIndex
        .clamp(0, widget.items.length - 1)
        .toDouble();
    if (!_dragging && (_indexController.value - clamped).abs() > 0.001) {
      _springTo(clamped);
    }
  }

  @override
  void dispose() {
    _indexController.dispose();
    _lensController.dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0}) {
    _indexController.animateWith(
      SpringSimulation(
        _kLiquidSpring,
        _indexController.value,
        target,
        velocity,
      ),
    );
  }

  void _select(int index) {
    final target = index.clamp(0, widget.items.length - 1);
    HapticFeedback.selectionClick();
    _lensController.forward().then((_) {
      if (mounted && !_dragging) {
        _lensController.reverse();
      }
    });
    _springTo(target.toDouble());
    if (target != widget.currentIndex) {
      widget.onSelected(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final inactiveColor = isDark
        ? const Color(0xFFA8ADB8)
        : const Color(0xFF565B68);
    final count = widget.items.length;
    const itemWidth = 108.0;
    const pillHeight = 36.0;
    const inset = 3.0;
    final totalTrackWidth = count * itemWidth + inset * 2;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF14161D).withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _dragging = true;
            _dragIndex = widget.currentIndex;
            _indexController.stop();
            _lensController.forward();
          },
          onHorizontalDragUpdate: (d) {
            if (!_dragging) return;
            final next = (_indexController.value + d.delta.dx / itemWidth)
                .clamp(0.0, (count - 1).toDouble());
            _indexController.value = next;
            final rounded = next.round().clamp(0, count - 1);
            if (rounded != _dragIndex) {
              _dragIndex = rounded;
              HapticFeedback.selectionClick();
            }
          },
          onHorizontalDragEnd: (d) {
            if (!_dragging) return;
            _dragging = false;
            _lensController.reverse();
            final vx = d.primaryVelocity ?? 0;
            var target = _indexController.value.round();
            if (vx.abs() > 260) {
              target = (target + (vx > 0 ? 1 : -1)).clamp(0, count - 1);
            } else {
              target = target.clamp(0, count - 1);
            }
            _springTo(
              target.toDouble(),
              velocity: (vx / itemWidth).clamp(-8.0, 8.0),
            );
            if (target != widget.currentIndex) {
              widget.onSelected(target);
            }
          },
          onHorizontalDragCancel: () {
            if (!_dragging) return;
            _dragging = false;
            _lensController.reverse();
            _springTo(widget.currentIndex.toDouble());
          },
          child: Container(
            width: totalTrackWidth,
            height: pillHeight,
            padding: const EdgeInsets.all(inset),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFF1F2F7),
              borderRadius: BorderRadius.circular(pillHeight / 2),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                width: 0.7,
              ),
            ),
            child: AnimatedBuilder(
              animation: Listenable.merge([_indexController, _lensController]),
              builder: (context, _) {
                final rawIdx = _indexController.value.clamp(
                  -0.06,
                  count - 1 + 0.06,
                );
                final velocityStretch =
                    (_indexController.velocity.abs() * 0.045).clamp(0.0, 0.24);
                final lens =
                    (Curves.easeOutCubic.transform(_lensController.value) +
                            velocityStretch)
                        .clamp(0.0, 1.0);
                const restH = pillHeight - inset * 2;
                final thumbH = restH + lens * 4.5;
                final thumbW =
                    itemWidth * (1.0 + lens * 0.08 + velocityStretch * 0.14);
                final centerX = (rawIdx + 0.5) * itemWidth;
                final left = (centerX - thumbW / 2).clamp(
                  -3.0,
                  count * itemWidth - thumbW + 3.0,
                );
                final activeIdx = rawIdx.round().clamp(0, count - 1);

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: left,
                      top: (restH - thumbH) / 2,
                      width: thumbW,
                      height: thumbH,
                      child: _LiquidGlassCapsule(
                        lens: lens,
                        isDark: isDark,
                        accentColor: accent,
                        width: thumbW,
                        height: thumbH,
                        restSurface: isDark
                            ? const Color(0xFF2B2E3C)
                            : Colors.white,
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < count; i++)
                          SizedBox(
                            width: itemWidth,
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _select(i),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        IconTheme(
                                          data: IconThemeData(
                                            size: 15,
                                            color: i == activeIdx
                                                ? accent
                                                : inactiveColor,
                                          ),
                                          child: widget.items[i].icon,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            widget.items[i].label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DefaultTextStyle.of(context)
                                                .style
                                                .copyWith(
                                                  fontSize: 12,
                                                  decoration:
                                                      TextDecoration.none,
                                                  fontWeight: i == activeIdx
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                  color: i == activeIdx
                                                      ? accent
                                                      : inactiveColor,
                                                ),
                                          ),
                                        ),
                                      ],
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
          ),
        ),
      ),
      ),
    );
  }
}
