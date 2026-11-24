/// Represents an offline GNSS satellite position fix with full spatial metrics.
class GnssLocation {
  final double latitude;
  final double longitude;
  final double altitude; // Altitude in meters above mean sea level
  final double accuracy; // Horizontal accuracy radius in meters
  final double speed; // In meters per second
  final double heading; // In degrees (0 - 360)
  final DateTime timestamp;
  final int satellitesInView;
  final int satellitesLocked;
  final double hdop; // Horizontal Dilution of Precision

  const GnssLocation({
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.speed,
    required this.heading,
    required this.timestamp,
    this.satellitesInView = 12,
    this.satellitesLocked = 8,
    this.hdop = 1.2,
  });

  /// True if accuracy is within typical high-confidence satellite lock (<= 15 meters)
  bool get hasReliableLock => accuracy > 0 && accuracy <= 15.0;
}
