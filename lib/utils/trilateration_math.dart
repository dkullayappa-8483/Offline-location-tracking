import 'dart:math' as math;

/// Mathematical spherical trigonometry, great-circle navigation,
/// and GNSS orbital trilateration equations.
class TrilaterationMath {
  static const double earthRadiusMeters = 6371000.0;
  static const double speedOfLight = 299792458.0; // m/s

  /// Calculates great-circle distance between two geodetic coordinates in meters
  /// using the Haversine formula.
  static double haversineDistance({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final double phi1 = lat1 * math.pi / 180.0;
    final double phi2 = lat2 * math.pi / 180.0;
    final double deltaPhi = (lat2 - lat1) * math.pi / 180.0;
    final double deltaLambda = (lon2 - lon1) * math.pi / 180.0;

    final double a = math.sin(deltaPhi / 2.0) * math.sin(deltaPhi / 2.0) +
        math.cos(phi1) * math.cos(phi2) *
        math.sin(deltaLambda / 2.0) * math.sin(deltaLambda / 2.0);

    final double c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));
    return earthRadiusMeters * c;
  }

  /// Calculates initial forward azimuth (bearing) in degrees (0° - 360°)
  /// from point 1 to point 2 using spherical trigonometry.
  static double calculateBearing({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final double phi1 = lat1 * math.pi / 180.0;
    final double phi2 = lat2 * math.pi / 180.0;
    final double deltaLambda = (lon2 - lon1) * math.pi / 180.0;

    final double y = math.sin(deltaLambda) * math.cos(phi2);
    final double x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final double theta = math.atan2(y, x);
    final double bearing = (theta * 180.0 / math.pi + 360.0) % 360.0;
    return bearing;
  }

  /// Converts bearing angle (0-360) into standard 16-point cardinal abbreviation
  static String bearingToCardinal(double bearing) {
    const directions = [
      'N', 'NNE', 'NE', 'ENE',
      'E', 'ESE', 'SE', 'SSE',
      'S', 'SSW', 'SW', 'WSW',
      'W', 'WNW', 'NW', 'NNW'
    ];
    final int index = ((bearing + 11.25) % 360 / 22.5).floor();
    return directions[index % 16];
  }

  /// Explanation of how GNSS hardware finds your position offline without signals:
  static const String trilaterationExplanation =
      'HOW GNSS CALCULATES YOUR POSITION OFFLINE:\n\n'
      '1. ORBITAL BROADCASTS: 31 GPS satellites, 24 GLONASS, 30 Galileo, and 35 BeiDou '
      'satellites orbit 20,200 km above Earth, continuously broadcasting atomic clock timestamps.\n\n'
      '2. SPEED OF LIGHT DISTANCE: Your phone\'s internal radio antenna records signal arrival time. '
      'Distance to satellite i is:\n'
      '   Pseudorange ρᵢ = c × (T_rx - T_tx) = √[(x - xᵢ)² + (y - yᵢ)² + (z - zᵢ)²] + c × Δt\n\n'
      '3. 4 SATELLITES FOR 4 UNKNOWNS: Each satellite defines a sphere in 3D space. '
      'The intersection of 3 spheres produces 2 points (one on Earth, one in outer space). '
      'A 4th satellite eliminates the space point and solves for your phone\'s internal clock bias Δt.\n\n'
      '4. WGS-84 ELLIPSOID: The Cartesian (X,Y,Z) coordinates are transformed mathematically '
      'into Latitude, Longitude, and Altitude above Mean Sea Level. Zero cellular, internet, or towers needed!';
}
