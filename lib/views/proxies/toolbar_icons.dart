import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Monochrome vector icons designed for the Proxies glass ribbon toolbar.
enum ProxiesToolbarIconKind {
  search,
  locate,
  region,
  all,
  card,
  list,
  sortAsc,
  sortDesc,
  sortBareAsc,
  sortBareDesc,
  quality,
  bolt,
  providers,
}

/// Crisp 24x24-scaled monochrome icon inheriting [IconTheme] color and size.
class ProxiesToolbarIcon extends StatelessWidget {
  const ProxiesToolbarIcon(
    this.kind, {
    super.key,
    this.size,
    this.color,
  });

  final ProxiesToolbarIconKind kind;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final resolvedSize = size ?? iconTheme.size ?? 19.0;
    final resolvedColor =
        color ?? iconTheme.color ?? Theme.of(context).colorScheme.onSurface;

    return SizedBox(
      width: resolvedSize,
      height: resolvedSize,
      child: CustomPaint(
        painter: _ProxiesToolbarIconPainter(
          kind: kind,
          color: resolvedColor,
        ),
      ),
    );
  }
}

class _ProxiesToolbarIconPainter extends CustomPainter {
  const _ProxiesToolbarIconPainter({
    required this.kind,
    required this.color,
  });

  final ProxiesToolbarIconKind kind;
  final Color color;

  Paint _stroke(double width, double scale) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  Paint _fill() {
    return Paint()
      ..color = color
      ..style = PaintingStyle.fill;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24.0;
    final dx = (size.width - 24.0 * scale) * 0.5;
    final dy = (size.height - 24.0 * scale) * 0.5;

    canvas.save();
    canvas.translate(dx, dy);

    switch (kind) {
      case ProxiesToolbarIconKind.search:
        final p = _stroke(1.95, scale);
        canvas.drawCircle(Offset(10.5 * scale, 10.5 * scale), 6.2 * scale, p);
        canvas.drawLine(
          Offset(15.1 * scale, 15.1 * scale),
          Offset(19.6 * scale, 19.6 * scale),
          p,
        );
      case ProxiesToolbarIconKind.locate:
        final path = Path()
          ..moveTo(19.55 * scale, 4.45 * scale)
          ..cubicTo(
            19.22 * scale,
            4.12 * scale,
            18.71 * scale,
            4.02 * scale,
            18.27 * scale,
            4.21 * scale,
          )
          ..lineTo(4.62 * scale, 10.12 * scale)
          ..cubicTo(
            3.81 * scale,
            10.47 * scale,
            3.85 * scale,
            11.63 * scale,
            4.69 * scale,
            11.92 * scale,
          )
          ..lineTo(10.35 * scale, 13.85 * scale)
          ..lineTo(12.28 * scale, 19.51 * scale)
          ..cubicTo(
            12.57 * scale,
            20.35 * scale,
            13.73 * scale,
            20.39 * scale,
            14.08 * scale,
            19.58 * scale,
          )
          ..lineTo(19.99 * scale, 5.93 * scale)
          ..cubicTo(
            20.18 * scale,
            5.49 * scale,
            20.08 * scale,
            4.98 * scale,
            19.55 * scale,
            4.45 * scale,
          )
          ..close();
        canvas.drawPath(path, _fill());
      case ProxiesToolbarIconKind.region:
        final path = Path()
          ..moveTo(3.5 * scale, 7.4 * scale)
          ..cubicTo(
            3.5 * scale,
            6.18 * scale,
            4.48 * scale,
            5.2 * scale,
            5.7 * scale,
            5.2 * scale,
          )
          ..lineTo(9.2 * scale, 5.2 * scale)
          ..cubicTo(
            9.85 * scale,
            5.2 * scale,
            10.45 * scale,
            5.5 * scale,
            10.85 * scale,
            6.02 * scale,
          )
          ..lineTo(11.75 * scale, 7.18 * scale)
          ..cubicTo(
            12.05 * scale,
            7.57 * scale,
            12.52 * scale,
            7.8 * scale,
            13.02 * scale,
            7.8 * scale,
          )
          ..lineTo(18.3 * scale, 7.8 * scale)
          ..cubicTo(
            19.52 * scale,
            7.8 * scale,
            20.5 * scale,
            8.78 * scale,
            20.5 * scale,
            10.0 * scale,
          )
          ..lineTo(20.5 * scale, 16.6 * scale)
          ..cubicTo(
            20.5 * scale,
            17.82 * scale,
            19.52 * scale,
            18.8 * scale,
            18.3 * scale,
            18.8 * scale,
          )
          ..lineTo(5.7 * scale, 18.8 * scale)
          ..cubicTo(
            4.48 * scale,
            18.8 * scale,
            3.5 * scale,
            17.82 * scale,
            3.5 * scale,
            16.6 * scale,
          )
          ..close();
        canvas.drawPath(path, _stroke(1.9, scale));
      case ProxiesToolbarIconKind.all:
        final p = _fill();
        const coords = [6.2, 12.0, 17.8];
        for (final cy in coords) {
          for (final cx in coords) {
            canvas.drawCircle(Offset(cx * scale, cy * scale), 1.65 * scale, p);
          }
        }
      case ProxiesToolbarIconKind.card:
        final p = _stroke(1.9, scale);
        final r = Radius.circular(2.0 * scale);
        for (final top in const [4.2, 13.2]) {
          for (final left in const [4.2, 13.2]) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  left * scale,
                  top * scale,
                  6.6 * scale,
                  6.6 * scale,
                ),
                r,
              ),
              p,
            );
          }
        }
      case ProxiesToolbarIconKind.list:
        final fill = _fill();
        final stroke = _stroke(1.95, scale);
        for (final cy in const [6.5, 12.0, 17.5]) {
          canvas.drawCircle(Offset(4.8 * scale, cy * scale), 1.35 * scale, fill);
          canvas.drawLine(
            Offset(8.8 * scale, cy * scale),
            Offset(20.0 * scale, cy * scale),
            stroke,
          );
        }
      case ProxiesToolbarIconKind.sortAsc:
        final p = _stroke(1.95, scale);
        canvas.drawLine(
          Offset(3.8 * scale, 6.8 * scale),
          Offset(8.6 * scale, 6.8 * scale),
          p,
        );
        canvas.drawLine(
          Offset(3.8 * scale, 12.0 * scale),
          Offset(11.0 * scale, 12.0 * scale),
          p,
        );
        canvas.drawLine(
          Offset(3.8 * scale, 17.2 * scale),
          Offset(13.4 * scale, 17.2 * scale),
          p,
        );
        canvas.drawLine(
          Offset(17.6 * scale, 18.6 * scale),
          Offset(17.6 * scale, 5.6 * scale),
          p,
        );
        final head = Path()
          ..moveTo(14.4 * scale, 8.8 * scale)
          ..lineTo(17.6 * scale, 5.6 * scale)
          ..lineTo(20.8 * scale, 8.8 * scale);
        canvas.drawPath(head, p);
      case ProxiesToolbarIconKind.sortDesc:
        final p = _stroke(1.95, scale);
        canvas.drawLine(
          Offset(3.8 * scale, 6.8 * scale),
          Offset(13.4 * scale, 6.8 * scale),
          p,
        );
        canvas.drawLine(
          Offset(3.8 * scale, 12.0 * scale),
          Offset(11.0 * scale, 12.0 * scale),
          p,
        );
        canvas.drawLine(
          Offset(3.8 * scale, 17.2 * scale),
          Offset(8.6 * scale, 17.2 * scale),
          p,
        );
        canvas.drawLine(
          Offset(17.6 * scale, 5.4 * scale),
          Offset(17.6 * scale, 18.4 * scale),
          p,
        );
        final head = Path()
          ..moveTo(14.4 * scale, 15.2 * scale)
          ..lineTo(17.6 * scale, 18.4 * scale)
          ..lineTo(20.8 * scale, 15.2 * scale);
        canvas.drawPath(head, p);
      case ProxiesToolbarIconKind.sortBareAsc:
        final p = _stroke(2.0, scale);
        canvas.drawLine(
          Offset(4.2 * scale, 6.8 * scale),
          Offset(10.2 * scale, 6.8 * scale),
          p,
        );
        canvas.drawLine(
          Offset(4.2 * scale, 12.0 * scale),
          Offset(15.0 * scale, 12.0 * scale),
          p,
        );
        canvas.drawLine(
          Offset(4.2 * scale, 17.2 * scale),
          Offset(19.8 * scale, 17.2 * scale),
          p,
        );
      case ProxiesToolbarIconKind.sortBareDesc:
        final p = _stroke(2.0, scale);
        canvas.drawLine(
          Offset(4.2 * scale, 6.8 * scale),
          Offset(19.8 * scale, 6.8 * scale),
          p,
        );
        canvas.drawLine(
          Offset(4.2 * scale, 12.0 * scale),
          Offset(15.0 * scale, 12.0 * scale),
          p,
        );
        canvas.drawLine(
          Offset(4.2 * scale, 17.2 * scale),
          Offset(10.2 * scale, 17.2 * scale),
          p,
        );
      case ProxiesToolbarIconKind.quality:
        final shield = Path()
          ..moveTo(12.0 * scale, 3.2 * scale)
          ..lineTo(5.0 * scale, 6.0 * scale)
          ..lineTo(5.0 * scale, 11.3 * scale)
          ..cubicTo(
            5.0 * scale,
            15.8 * scale,
            8.0 * scale,
            19.3 * scale,
            12.0 * scale,
            20.8 * scale,
          )
          ..cubicTo(
            16.0 * scale,
            19.3 * scale,
            19.0 * scale,
            15.8 * scale,
            19.0 * scale,
            11.3 * scale,
          )
          ..lineTo(19.0 * scale, 6.0 * scale)
          ..close();
        canvas.drawPath(shield, _stroke(1.9, scale));
        final pulse = Path()
          ..moveTo(8.2 * scale, 12.2 * scale)
          ..lineTo(9.9 * scale, 12.2 * scale)
          ..lineTo(11.1 * scale, 9.6 * scale)
          ..lineTo(13.0 * scale, 14.6 * scale)
          ..lineTo(14.2 * scale, 12.2 * scale)
          ..lineTo(15.8 * scale, 12.2 * scale);
        canvas.drawPath(pulse, _stroke(1.8, scale));
      case ProxiesToolbarIconKind.bolt:
        final path = Path()
          ..moveTo(11.9 * scale, 3.5 * scale)
          ..lineTo(16.2 * scale, 3.5 * scale)
          ..lineTo(13.1 * scale, 10.5 * scale)
          ..lineTo(16.3 * scale, 10.5 * scale)
          ..lineTo(8.3 * scale, 20.5 * scale)
          ..lineTo(11.1 * scale, 12.8 * scale)
          ..lineTo(7.8 * scale, 12.8 * scale)
          ..close();
        canvas.drawPath(path, _fill());
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85 * scale
            ..strokeJoin = StrokeJoin.round,
        );
      case ProxiesToolbarIconKind.providers:
        final p = _stroke(1.9, scale);
        final r = Radius.circular(2.1 * scale);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              4.0 * scale,
              4.5 * scale,
              16.0 * scale,
              6.2 * scale,
            ),
            r,
          ),
          p,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              4.0 * scale,
              13.3 * scale,
              16.0 * scale,
              6.2 * scale,
            ),
            r,
          ),
          p,
        );
        final dot = _fill();
        canvas.drawCircle(Offset(7.6 * scale, 7.6 * scale), 0.9 * scale, dot);
        canvas.drawCircle(Offset(7.6 * scale, 16.4 * scale), 0.9 * scale, dot);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProxiesToolbarIconPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}

/// Smooth monochrome circular progress arc spinner matching the toolbar icons.
class ProxiesToolbarSpinner extends StatefulWidget {
  const ProxiesToolbarSpinner({
    super.key,
    this.size,
    this.color,
  });

  final double? size;
  final Color? color;

  @override
  State<ProxiesToolbarSpinner> createState() => _ProxiesToolbarSpinnerState();
}

class _ProxiesToolbarSpinnerState extends State<ProxiesToolbarSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final resolvedSize = widget.size ?? iconTheme.size ?? 19.0;
    final resolvedColor =
        widget.color ??
        iconTheme.color ??
        Theme.of(context).colorScheme.onSurface;

    return RotationTransition(
      turns: _controller,
      child: SizedBox(
        width: resolvedSize,
        height: resolvedSize,
        child: CustomPaint(
          painter: _ProxiesToolbarSpinnerPainter(color: resolvedColor),
        ),
      ),
    );
  }
}

class _ProxiesToolbarSpinnerPainter extends CustomPainter {
  const _ProxiesToolbarSpinnerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24.0;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = 7.8 * scale;
    final strokeWidth = 2.1 * scale;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi * 0.5,
      math.pi * (4.0 / 3.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ProxiesToolbarSpinnerPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
