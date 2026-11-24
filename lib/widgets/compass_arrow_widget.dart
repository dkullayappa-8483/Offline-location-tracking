import 'dart:math' as math;
import 'package:flutter/material.dart';

class CompassArrowWidget extends StatelessWidget {
  final double targetBearing; // Angle to waypoint (0-360)
  final double userHeading; // Current device heading (0-360)
  final double distanceMeters;
  final String cardinal;
  final String targetTitle;

  const CompassArrowWidget({
    super.key,
    required this.targetBearing,
    this.userHeading = 0.0,
    required this.distanceMeters,
    required this.cardinal,
    required this.targetTitle,
  });

  @override
  Widget build(BuildContext context) {
    // Relative angle between device heading and destination bearing
    final double relativeAngle = (targetBearing - userHeading + 360.0) % 360.0;
    final double rad = relativeAngle * math.pi / 180.0;

    String distStr;
    if (distanceMeters < 1000) {
      distStr = '${distanceMeters.toStringAsFixed(0)} m';
    } else {
      distStr = '${(distanceMeters / 1000.0).toStringAsFixed(2)} km';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131B26),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.navigation, color: Color(0xFF00E5FF), size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'NAVIGATE TO: $targetTitle',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Text(
                'BEARING ${targetBearing.toStringAsFixed(0)}° ($cardinal)',
                style: const TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Central Rotating Arrow & Distance
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Directional Pointer Dial
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0B1118),
                  border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.5), width: 1.5),
                ),
                child: Center(
                  child: Transform.rotate(
                    angle: rad,
                    child: const Icon(
                      Icons.navigation,
                      color: Color(0xFF00E5FF),
                      size: 38,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 24),

              // Distance Readout
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'STRAIGHT-LINE RANGE',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    distStr,
                    style: const TextStyle(
                      color: Color(0xFF00E676),
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
