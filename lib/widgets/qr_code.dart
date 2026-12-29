import 'package:flutter/material.dart';
import 'package:quanclash/common/qr_code.dart';

/// Crisp vector-rendered QR code widget with a standard 4-module quiet zone.
class QrCodeView extends StatelessWidget {
  const QrCodeView({
    super.key,
    required this.matrix,
    this.size = 216,
    this.borderRadius = 16,
    this.foregroundColor = Colors.black,
    this.backgroundColor = Colors.white,
    this.quietZoneModules = 4,
  });

  final QrCodeMatrix matrix;
  final double size;
  final double borderRadius;
  final Color foregroundColor;
  final Color backgroundColor;
  final int quietZoneModules;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        size: Size.square(size),
        painter: _QrCodePainter(
          matrix: matrix,
          foregroundColor: foregroundColor,
          backgroundColor: backgroundColor,
          quietZoneModules: quietZoneModules,
        ),
      ),
    );
  }
}

class _QrCodePainter extends CustomPainter {
  const _QrCodePainter({
    required this.matrix,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.quietZoneModules,
  });

  final QrCodeMatrix matrix;
  final Color foregroundColor;
  final Color backgroundColor;
  final int quietZoneModules;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final totalModules = matrix.size + quietZoneModules * 2;
    final moduleSize = size.width / totalModules;
    final fgPaint = Paint()
      ..color = foregroundColor
      ..isAntiAlias = false;

    for (var row = 0; row < matrix.size; row++) {
      for (var col = 0; col < matrix.size; col++) {
        if (!matrix.isDark(row, col)) {
          continue;
        }
        final left = ((col + quietZoneModules) * moduleSize).floorToDouble();
        final top = ((row + quietZoneModules) * moduleSize).floorToDouble();
        final right =
            ((col + quietZoneModules + 1) * moduleSize).ceilToDouble();
        final bottom =
            ((row + quietZoneModules + 1) * moduleSize).ceilToDouble();
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), fgPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter oldDelegate) {
    return oldDelegate.matrix != matrix ||
        oldDelegate.foregroundColor != foregroundColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.quietZoneModules != quietZoneModules;
  }
}
