import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/satellite_info.dart';

class SkyPlotWidget extends StatelessWidget {
  final List<SatelliteInfo> satellites;
  final double userHeading;
  final double size;

  const SkyPlotWidget({
    super.key,
    required this.satellites,
    this.userHeading = 0.0,
    this.size = 260.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1722),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withOpacity(0.08),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _SkyPlotPainter(
          satellites: satellites,
          userHeading: userHeading,
        ),
      ),
    );
  }
}

class _SkyPlotPainter extends CustomPainter {
  final List<SatelliteInfo> satellites;
  final double userHeading;

  _SkyPlotPainter({required this.satellites, required this.userHeading});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final radius = size.width / 2.0 - 14.0;

    // 1. Draw Elevation Rings (0° horizon, 30°, 60°, 90° zenith)
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, radius, gridPaint); // 0° horizon
    canvas.drawCircle(center, radius * (2.0 / 3.0), gridPaint); // 30° elevation
    canvas.drawCircle(center, radius * (1.0 / 3.0), gridPaint); // 60° elevation

    // Crosshairs (N-S, E-W)
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), gridPaint);
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), gridPaint);

    // 2. Cardinal Labels (N, E, S, W)
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    void drawCardinal(String text, Offset pos, Color color) {
      textPainter.text = TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(pos.dx - textPainter.width / 2, pos.dy - textPainter.height / 2));
    }

    drawCardinal('N', Offset(center.dx, center.dy - radius - 8), const Color(0xFF00E5FF));
    drawCardinal('S', Offset(center.dx, center.dy + radius + 8), Colors.white54);
    drawCardinal('E', Offset(center.dx + radius + 8, center.dy), Colors.white54);
    drawCardinal('W', Offset(center.dx - radius - 8, center.dy), Colors.white54);

    // 3. Plot Satellites
    for (final sat in satellites) {
      // Polar radius: Zenith (90°) is at center (r=0), Horizon (0°) is at outer ring (r=radius)
      final double r = radius * (1.0 - (sat.elevation.clamp(0.0, 90.0) / 90.0));
      final double azRad = (sat.azimuth * math.pi / 180.0);

      final double satX = center.dx + r * math.sin(azRad);
      final double satY = center.dy - r * math.cos(azRad);
      final satOffset = Offset(satX, satY);

      // Outer glow for satellites actively solving position
      if (sat.isUsedInFix) {
        final glowPaint = Paint()
          ..color = sat.constellationColor.withOpacity(0.3)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(satOffset, 10, glowPaint);
      }

      // Satellite Vehicle Dot
      final dotPaint = Paint()
        ..color = sat.isUsedInFix ? sat.constellationColor : sat.constellationColor.withOpacity(0.5)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(satOffset, sat.isUsedInFix ? 6.5 : 4.5, dotPaint);

      // PRN Text label
      textPainter.text = TextSpan(
        text: '${sat.prn}',
        style: const TextStyle(
          color: Colors.black,
          fontSize: 8,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(satX - textPainter.width / 2, satY - textPainter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPlotPainter oldDelegate) => true;
}
