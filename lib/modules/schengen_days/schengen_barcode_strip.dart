// lib/modules/schengen_days/schengen_barcode_strip.dart
import 'package:flutter/material.dart';
import '../../core/app_theme.dart';

class SchengenBarcodeStrip extends StatelessWidget {
  final List<bool> days; // length 180
  final double height;

  const SchengenBarcodeStrip({super.key, required this.days, this.height = 36});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarcodePainter(
          days: days,
          inColor: AppTheme.navy, // dark blue “IN”
          outColor: const Color(
            0xFF6FAFD6,
          ), // sea blue “OUT” (nautical chart feel)
        ),
      ),
    );
  }
}

class _BarcodePainter extends CustomPainter {
  final List<bool> days;
  final Color inColor;
  final Color outColor;

  _BarcodePainter({
    required this.days,
    required this.inColor,
    required this.outColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;

    final paint = Paint()..style = PaintingStyle.fill;
    final barWidth = size.width / days.length;

    for (int i = 0; i < days.length; i++) {
      paint.color = days[i] ? inColor : outColor.withOpacity(0.85);
      final x = i * barWidth;
      canvas.drawRect(Rect.fromLTWH(x, 0, barWidth, size.height), paint);
    }

    // Optional: thin “today” marker at the end
    final marker = Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width - 0.5, 0),
      Offset(size.width - 0.5, size.height),
      marker,
    );
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) {
    return oldDelegate.days != days ||
        oldDelegate.inColor != inColor ||
        oldDelegate.outColor != outColor;
  }
}
