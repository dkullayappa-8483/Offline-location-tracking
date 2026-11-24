import 'package:flutter/material.dart';

/// Represents a single GNSS satellite vehicle in orbit transmitting signals to the receiver.
class SatelliteInfo {
  final int prn; // Pseudo-Random Noise code / Satellite ID
  final String constellation; // GPS (USA), GLONASS (RU), Galileo (EU), BeiDou (CN)
  final double elevation; // 0° (horizon) to 90° (directly overhead / zenith)
  final double azimuth; // 0° to 360° clockwise from True North
  final double snr; // Signal-to-Noise ratio (C/N0 in dB-Hz, 10 - 45)
  final bool isUsedInFix; // True if receiver solved position using this satellite

  const SatelliteInfo({
    required this.prn,
    required this.constellation,
    required this.elevation,
    required this.azimuth,
    required this.snr,
    required this.isUsedInFix,
  });

  Color get constellationColor {
    switch (constellation) {
      case 'GPS':
        return const Color(0xFF00E5FF); // Cyan
      case 'GLONASS':
        return const Color(0xFFFF5252); // Coral Red
      case 'Galileo':
        return const Color(0xFF00E676); // Emerald Green
      case 'BeiDou':
        return const Color(0xFFFFD600); // Amber Yellow
      default:
        return Colors.white70;
    }
  }
}
