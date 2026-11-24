import 'package:flutter_test/flutter_test.dart';
import 'package:offlinetrek_gps/utils/coordinate_math.dart';
import 'package:offlinetrek_gps/utils/offline_geocoder.dart';
import 'package:offlinetrek_gps/utils/trilateration_math.dart';

void main() {
  group('Offline Mathematical Geocoding & Geodetic Algorithms Test', () {
    test('Offline geocoder resolves Bengaluru coordinates to City & State', () {
      final geo = OfflineGeocoder.lookup(12.9716, 77.5946);
      expect(geo['title'], contains('Bengaluru'));
      expect(geo['subtitle'], contains('Karnataka'));
      expect(geo['full'], contains('India'));
    });

    test('Offline geocoder resolves Anantapur and Dharmavaram to Andhra Pradesh', () {
      final anantapur = OfflineGeocoder.lookup(14.6819, 77.6006);
      expect(anantapur['title'], contains('Anantapur'));
      expect(anantapur['subtitle'], contains('Andhra Pradesh'));

      final dharmavaram = OfflineGeocoder.lookup(14.4137, 77.7126);
      expect(dharmavaram['title'], contains('Dharmavaram'));
      expect(dharmavaram['subtitle'], contains('Andhra Pradesh'));

      final kurnool = OfflineGeocoder.lookup(15.8281, 78.0373);
      expect(kurnool['title'], contains('Kurnool'));
      expect(kurnool['subtitle'], contains('Andhra Pradesh'));
    });

    test('DMS conversion calculates degrees, minutes, and seconds properly', () {
      final dms = CoordinateMath.toDMS(28.6139, 77.2090);
      expect(dms, contains('28° 36\''));
      expect(dms, contains('77° 12\''));
      expect(dms, contains('N'));
      expect(dms, contains('E'));
    });

    test('UTM Projection calculates Zone and Easting/Northing meters', () {
      final utm = CoordinateMath.toUTM(48.8584, 2.2945);
      expect(utm, contains('Zone 31N'));
      expect(utm, contains('E'));
      expect(utm, contains('N'));
    });

    test('Plus Code generates offline spatial base-20 hash', () {
      final code = CoordinateMath.toPlusCode(12.9716, 77.5946);
      expect(code, contains('+'));
      expect(code.length, greaterThanOrEqualTo(10));
    });
  });
}
