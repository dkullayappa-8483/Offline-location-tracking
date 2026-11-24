import 'dart:math' as math;

/// Complete mathematical coordinate conversion and offline spatial projection engine.
/// All algorithms operate 100% offline using WGS-84 geodetic equations.
class CoordinateMath {
  // WGS-84 Geodetic Reference Ellipsoid Constants
  static const double a = 6378137.0; // Semi-major axis (meters)
  static const double f = 1.0 / 298.257223563; // Flattening
  static const double b = 6356752.314245; // Semi-minor axis (meters)
  static const double eSq = (a * a - b * b) / (a * a); // First eccentricity squared (~0.00669438)
  static const double k0 = 0.9996; // UTM Central meridian scale factor

  /// Format as standard Decimal Degrees: e.g. "12.97159° N, 77.59456° E"
  static String toDD(double lat, double lng) {
    final latDir = lat >= 0 ? 'N' : 'S';
    final lngDir = lng >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(5)}° $latDir, ${lng.abs().toStringAsFixed(5)}° $lngDir';
  }

  /// Convert to Degrees, Minutes, Seconds (DMS): e.g. "12° 58' 17.7" N, 77° 35' 40.4" E"
  static String toDMS(double lat, double lng) {
    String formatSingle(double val, bool isLat) {
      final dir = isLat ? (val >= 0 ? 'N' : 'S') : (val >= 0 ? 'E' : 'W');
      final absVal = val.abs();
      final d = absVal.floor();
      final minFloat = (absVal - d) * 60;
      final m = minFloat.floor();
      final s = (minFloat - m) * 60;
      return '$d° $m\' ${s.toStringAsFixed(1)}" $dir';
    }

    return '${formatSingle(lat, true)}, ${formatSingle(lng, false)}';
  }

  /// Convert to Degrees Decimal Minutes (DDM - Maritime/Aviation SAR standard):
  /// e.g. "12° 58.295' N, 77° 35.673' E"
  static String toDDM(double lat, double lng) {
    String formatSingle(double val, bool isLat) {
      final dir = isLat ? (val >= 0 ? 'N' : 'S') : (val >= 0 ? 'E' : 'W');
      final absVal = val.abs();
      final d = absVal.floor();
      final m = (absVal - d) * 60;
      return '$d° ${m.toStringAsFixed(3)}\' $dir';
    }

    return '${formatSingle(lat, true)}, ${formatSingle(lng, false)}';
  }

  /// Universal Transverse Mercator (UTM) Mathematical Projection
  /// Converts Latitude/Longitude to standard Military / Topographic Grid Easting & Northing in meters.
  static String toUTM(double lat, double lng) {
    if (lat < -80.0 || lat > 84.0) {
      return 'Outside UTM range (-80° to +84°)';
    }

    // 1. Calculate UTM Zone (1 to 60)
    int zone = ((lng + 180.0) / 6.0).floor() + 1;
    if (zone < 1) zone = 1;
    if (zone > 60) zone = 60;

    final double centralLng = ((zone - 1) * 6 - 180 + 3).toDouble();

    // 2. Trigonometric radian conversions
    final double phi = lat * math.pi / 180.0;
    final double lambda = lng * math.pi / 180.0;
    final double lambda0 = centralLng * math.pi / 180.0;

    final double sinPhi = math.sin(phi);
    final double cosPhi = math.cos(phi);
    final double tanPhi = math.tan(phi);

    // 3. Ellipsoidal radii of curvature
    final double n = a / math.sqrt(1.0 - eSq * sinPhi * sinPhi);
    final double t = tanPhi * tanPhi;
    final double c = (eSq / (1.0 - eSq)) * cosPhi * cosPhi;
    final double deltaLambda = (lambda - lambda0) * cosPhi;

    // 4. Meridian Arc Distance (M)
    final double m = a * (
      (1.0 - eSq / 4.0 - 3.0 * eSq * eSq / 64.0 - 5.0 * eSq * eSq * eSq / 256.0) * phi
      - (3.0 * eSq / 8.0 + 3.0 * eSq * eSq / 32.0 + 45.0 * eSq * eSq * eSq / 1024.0) * math.sin(2.0 * phi)
      + (15.0 * eSq * eSq / 256.0 + 45.0 * eSq * eSq * eSq / 1024.0) * math.sin(4.0 * phi)
      - (35.0 * eSq * eSq * eSq / 3072.0) * math.sin(6.0 * phi)
    );

    // 5. Easting (meters)
    final double easting = 500000.0 + k0 * n * (
      deltaLambda
      + (1.0 - t + c) * math.pow(deltaLambda, 3) / 6.0
      + (5.0 - 18.0 * t + t * t + 72.0 * c - 58.0 * (eSq / (1.0 - eSq))) * math.pow(deltaLambda, 5) / 120.0
    );

    // 6. Northing (meters) - false northing of 10,000,000 in Southern Hemisphere
    double northing = k0 * (
      m + n * tanPhi * (
        (deltaLambda * deltaLambda) / 2.0
        + (5.0 - t + 9.0 * c + 4.0 * c * c) * math.pow(deltaLambda, 4) / 24.0
        + (61.0 - 58.0 * t + t * t + 600.0 * c - 330.0 * (eSq / (1.0 - eSq))) * math.pow(deltaLambda, 6) / 720.0
      )
    );

    final String hemi = lat >= 0 ? 'N' : 'S';
    if (lat < 0) {
      northing += 10000000.0;
    }

    return 'Zone ${zone}$hemi  E ${easting.toStringAsFixed(0)}m  N ${northing.toStringAsFixed(0)}m';
  }

  /// Open Location Code (Plus Code) - Mathematical Base-20 Spatial Hash
  /// Encodes any position on Earth into an 8 or 10 character code with zero network.
  static String toPlusCode(double lat, double lng) {
    const String codeAlphabet = '23456789CFGHJMPQRVWX';

    // Normalize coordinates
    double normLat = math.min(90.0, math.max(-90.0, lat)) + 90.0;
    double normLng = ((lng + 180.0) % 360.0);
    if (normLng < 0) normLng += 360.0;

    final buffer = StringBuffer();

    // 10-character resolution (~3m x 3m precision)
    double latVal = normLat;
    double lngVal = normLng;

    final latGrid = [20.0, 1.0, 0.05, 0.0025, 0.000125];
    final lngGrid = [20.0, 1.0, 0.05, 0.0025, 0.000125];

    for (int i = 0; i < 4; i++) {
      final latDigit = (latVal / latGrid[i]).floor();
      final lngDigit = (lngVal / lngGrid[i]).floor();

      latVal -= latDigit * latGrid[i];
      lngVal -= lngDigit * lngGrid[i];

      buffer.write(codeAlphabet[math.min(19, math.max(0, latDigit))]);
      buffer.write(codeAlphabet[math.min(19, math.max(0, lngDigit))]);

      if (i == 3) {
        buffer.write('+');
      }
    }

    // Add 2 refinement digits
    final latDigit = (latVal / latGrid[4]).floor();
    final lngDigit = (lngVal / lngGrid[4]).floor();
    buffer.write(codeAlphabet[math.min(19, math.max(0, latDigit))]);
    buffer.write(codeAlphabet[math.min(19, math.max(0, lngDigit))]);

    return buffer.toString();
  }

  /// Computes approximate solar azimuth (compass direction of the sun)
  /// and elevation from geographic coordinates and UTC time.
  /// Allows visual offline cardinal orientation during daylight!
  static Map<String, double> calculateSolarPosition(double lat, double lng, DateTime timeUtc) {
    final int dayOfYear = timeUtc.difference(DateTime.utc(timeUtc.year, 1, 1)).inDays + 1;
    final double hourUtc = timeUtc.hour + timeUtc.minute / 60.0 + timeUtc.second / 3600.0;

    // Fractional year in radians
    final double gamma = 2.0 * math.pi / 365.0 * (dayOfYear - 1 + (hourUtc - 12.0) / 24.0);

    // Equation of time in minutes
    final double eqtime = 229.18 * (
      0.000075 + 0.001868 * math.cos(gamma) - 0.032077 * math.sin(gamma)
      - 0.014615 * math.cos(2 * gamma) - 0.040849 * math.sin(2 * gamma)
    );

    // Solar declination angle (radians)
    final double decl = 0.006918 - 0.399912 * math.cos(gamma) + 0.070257 * math.sin(gamma)
      - 0.006758 * math.cos(2 * gamma) + 0.000907 * math.sin(2 * gamma)
      - 0.002697 * math.cos(3 * gamma) + 0.00148 * math.sin(3 * gamma);

    // True solar time in minutes
    final double timeOffset = eqtime + 4.0 * lng;
    double tst = hourUtc * 60.0 + timeOffset;
    while (tst > 1440) {
      tst -= 1440;
    }
    while (tst < 0) {
      tst += 1440;
    }

    // Solar hour angle (degrees to radians)
    final double ha = (tst / 4.0 - 180.0) * math.pi / 180.0;
    final double latRad = lat * math.pi / 180.0;

    // Solar Zenith Angle (radians)
    final double cosZenith = math.sin(latRad) * math.sin(decl) + math.cos(latRad) * math.cos(decl) * math.cos(ha);
    final double zenith = math.acos(math.max(-1.0, math.min(1.0, cosZenith)));
    final double elevation = 90.0 - (zenith * 180.0 / math.pi);

    // Solar Azimuth Angle (degrees clockwise from North)
    final double cosAzimuth = (math.sin(decl) - math.sin(latRad) * cosZenith) / (math.cos(latRad) * math.sin(zenith));
    double azimuth = math.acos(math.max(-1.0, math.min(1.0, cosAzimuth))) * 180.0 / math.pi;
    if (ha > 0) {
      azimuth = 360.0 - azimuth;
    }

    return {
      'azimuth': azimuth,
      'elevation': elevation,
    };
  }
}
