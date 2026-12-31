import 'package:flutter/material.dart';

/// Vector Möbius infinity ribbon icon for Proxy Chains.
///
/// Renders cleanly at any desktop DPI scale (100%–200%+) with uniform
/// circular lobes, an unbroken top-left to bottom-right crossing, and a clean
/// symmetrical gap on the opposite diagonal. Inherits [IconTheme] color and
/// size when omitted.
class MobiusIcon extends StatelessWidget {
  const MobiusIcon({
    super.key,
    this.size,
    this.color,
    this.strokeWidth,
  });

  final double? size;
  final Color? color;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final resolvedSize = size ?? iconTheme.size ?? 18.0;
    final resolvedColor =
        color ?? iconTheme.color ?? Theme.of(context).colorScheme.onSurface;
    final baseStroke = resolvedSize <= 15.5 ? 2.35 : 2.15;
    final resolvedStroke = strokeWidth ?? (baseStroke * (resolvedSize / 24.0));

    return SizedBox(
      width: resolvedSize,
      height: resolvedSize,
      child: CustomPaint(
        painter: _MobiusPainter(
          color: resolvedColor,
          strokeWidth: resolvedStroke,
        ),
      ),
    );
  }
}

class _MobiusPainter extends CustomPainter {
  const _MobiusPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final gapInset = size.width <= 15.5 ? 9.65 : 9.75;
    final gapFar = 24.0 - gapInset;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(gapInset * scale, gapFar * scale)
      ..lineTo(9.28 * scale, 14.72 * scale)
      ..arcToPoint(
        Offset(9.28 * scale, 9.28 * scale),
        radius: Radius.circular(3.85 * scale),
        largeArc: true,
        clockwise: true,
      )
      ..lineTo(14.72 * scale, 14.72 * scale)
      ..arcToPoint(
        Offset(14.72 * scale, 9.28 * scale),
        radius: Radius.circular(3.85 * scale),
        largeArc: true,
        clockwise: false,
      )
      ..lineTo(gapFar * scale, gapInset * scale);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_MobiusPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
