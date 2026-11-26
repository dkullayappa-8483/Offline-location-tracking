import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../utils/coordinate_math.dart';
import '../utils/offline_geocoder.dart';
import '../utils/trilateration_math.dart';

class GeocodingResult {
  final String title;
  final String subtitle;
  final String full;
  final String proximity;
  final bool isOnline;
  final String provider;
  final String street;
  final String locality;
  final String city;
  final String district;
  final String state;
  final String postcode;
  final String plusCode;

  const GeocodingResult({
    required this.title,
    required this.subtitle,
    required this.full,
    required this.proximity,
    required this.isOnline,
    required this.provider,
    this.street = '',
    this.locality = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.postcode = '',
    this.plusCode = '',
  });

  factory GeocodingResult.offline(Map<String, String> data, [double? lat, double? lng]) {
    final code = (lat != null && lng != null)
        ? CoordinateMath.toPlusCode(lat, lng)
        : (data['plusCode'] ?? '');
    final title = data['title'] ?? 'Standing Location';
    final subtitle = data['subtitle'] ?? 'Offline Region';
    final full = code.isNotEmpty ? '${data['full'] ?? title} • Plus Code: $code' : (data['full'] ?? title);

    return GeocodingResult(
      title: title,
      subtitle: subtitle,
      full: full,
      proximity: data['proximity'] ?? 'Calculated via Satellites',
      isOnline: false,
      provider: '100% Offline Geodetic Solver',
      plusCode: code,
      city: title,
      state: subtitle,
    );
  }
}

/// Hybrid Geocoding Service:
/// - When Online: Queries high-precision Komoot Photon (exact building, street, colony, pincode)
///   and BigDataCloud APIs with zero rate-limit blocks.
/// - When Offline: Solves exact digital address via Plus Code + mathematical geodetic database.
class GeocodingService {
  static final GeocodingService instance = GeocodingService._init();
  GeocodingService._init();

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4);

  static final List<Map<String, dynamic>> _savedPlaces = [];

  double? _cachedLat;
  double? _cachedLng;
  GeocodingResult? _cachedResult;
  DateTime? _lastFetchTime;

  /// Check whether mobile has active Internet connectivity
  Future<bool> checkInternet() async {
    try {
      final lookup = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 2));
      return lookup.isNotEmpty && lookup[0].rawAddress.isNotEmpty;
    } catch (_) {
      try {
        final lookup2 = await InternetAddress.lookup('cloudflare.com')
            .timeout(const Duration(seconds: 2));
        return lookup2.isNotEmpty && lookup2[0].rawAddress.isNotEmpty;
      } catch (_) {
        return false;
      }
    }
  }

  /// Resolve exact human-readable location (street, road, colony, village, city, pin)
  Future<GeocodingResult> resolveLocation(double lat, double lng) async {
    final plusCode = CoordinateMath.toPlusCode(lat, lng);

    // 1. Cache hit (if moved less than 15 meters and within 15 seconds)
    if (_cachedLat != null && _cachedLng != null && _cachedResult != null && _lastFetchTime != null) {
      final dLat = (lat - _cachedLat!).abs();
      final dLng = (lng - _cachedLng!).abs();
      final elapsed = DateTime.now().difference(_lastFetchTime!);
      if (dLat < 0.00015 && dLng < 0.00015 && elapsed.inSeconds < 15) {
        return _cachedResult!;
      }
    }

    // 2. Offline fallback & check if within 600m of previously saved online location
    GeocodingResult? cachedOnlineNearby;
    for (final saved in _savedPlaces) {
      final sLat = saved['lat'] as double;
      final sLng = saved['lng'] as double;
      final dist = TrilaterationMath.haversineDistance(
        lat1: lat, lon1: lng, lat2: sLat, lon2: sLng,
      );
      if (dist < 600) {
        final r = saved['result'] as GeocodingResult;
        cachedOnlineNearby = GeocodingResult(
          title: r.title,
          subtitle: r.subtitle,
          full: r.full,
          proximity: 'Within ${dist.toStringAsFixed(0)}m of ${r.title}',
          isOnline: false,
          provider: 'Offline GNSS + Cached High-Precision Geo',
          street: r.street,
          locality: r.locality,
          city: r.city,
          district: r.district,
          state: r.state,
          postcode: r.postcode,
          plusCode: plusCode,
        );
        break;
      }
    }

    final offlineData = OfflineGeocoder.lookup(lat, lng);
    final offlineResult = cachedOnlineNearby ?? GeocodingResult.offline(offlineData, lat, lng);

    // 3. Check connectivity
    final hasInternet = await checkInternet();
    if (!hasInternet) {
      _cachedLat = lat;
      _cachedLng = lng;
      _cachedResult = offlineResult;
      _lastFetchTime = DateTime.now();
      return offlineResult;
    }

    // 4. Primary High-Precision Engine: Komoot Photon (Exact building, street, locality, pincode)
    try {
      final photonUri = Uri.parse(
        'https://photon.komoot.io/reverse?lat=$lat&lon=$lng',
      );
      final req = await _client.getUrl(photonUri).timeout(const Duration(seconds: 4));
      req.headers.set('User-Agent', 'OfflineLocationGPS/1.0 (Android Exact Finder)');
      final resp = await req.close().timeout(const Duration(seconds: 4));

      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;
        final features = json['features'] as List<dynamic>?;

        if (features != null && features.isNotEmpty) {
          final props = features[0]['properties'] as Map<String, dynamic>? ?? {};

          final name = props['name'] as String? ?? '';
          final street = props['street'] as String? ?? '';
          final locality = props['locality'] as String? ?? props['district'] as String? ?? '';
          final city = props['city'] as String? ?? props['town'] as String? ?? '';
          final county = props['county'] as String? ?? '';
          final state = props['state'] as String? ?? '';
          final country = props['country'] as String? ?? 'India';
          final postcode = props['postcode'] as String? ?? '';

          // Build exact specific title (e.g., "Samira Hospital, Anantapur Main Road" or "Gandhi Road, Ram Nagar")
          final titleParts = <String>[];
          if (name.isNotEmpty) titleParts.add(name);
          if (street.isNotEmpty && !titleParts.contains(street)) titleParts.add(street);
          if (locality.isNotEmpty && !titleParts.contains(locality) && titleParts.length < 2) titleParts.add(locality);

          String title = '';
          if (titleParts.isNotEmpty) {
            title = titleParts.join(', ');
          } else if (city.isNotEmpty) {
            title = city;
          } else {
            title = offlineData['title'] ?? 'Standing Location';
          }

          // Build subtitle (City, Mandal/County, State, PIN)
          final subParts = <String>[];
          if (city.isNotEmpty && !title.contains(city)) subParts.add(city);
          if (county.isNotEmpty && !title.contains(county) && !subParts.contains(county)) subParts.add(county);
          if (state.isNotEmpty) subParts.add(state);
          if (postcode.isNotEmpty) subParts.add('PIN: $postcode');

          final subtitle = subParts.isNotEmpty ? subParts.join(', ') : (offlineData['subtitle'] ?? '');

          // Full detailed address string
          final fullParts = <String>[];
          if (title.isNotEmpty) fullParts.add(title);
          if (subtitle.isNotEmpty) fullParts.add(subtitle);
          if (country.isNotEmpty) fullParts.add(country);
          fullParts.add('Plus Code: $plusCode');
          final full = fullParts.join(' • ');

          final result = GeocodingResult(
            title: title,
            subtitle: subtitle,
            full: full,
            proximity: 'Exact Street & Landmark (Live Fix)',
            isOnline: true,
            provider: 'High-Precision Street Geocoder',
            street: street,
            locality: locality,
            city: city,
            district: county,
            state: state,
            postcode: postcode,
            plusCode: plusCode,
          );

          _savedPlaces.add({'lat': lat, 'lng': lng, 'result': result});
          _cachedLat = lat;
          _cachedLng = lng;
          _cachedResult = result;
          _lastFetchTime = DateTime.now();
          return result;
        }
      }
    } catch (e) {
      debugPrint('Photon geocoder fallback to BigDataCloud: $e');
    }

    // 5. Secondary High-Precision Engine: BigDataCloud Reverse Geocode
    try {
      final bdcUri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=en',
      );
      final req = await _client.getUrl(bdcUri).timeout(const Duration(seconds: 4));
      final resp = await req.close().timeout(const Duration(seconds: 4));

      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;

        final locality = json['locality'] as String? ?? '';
        final city = json['city'] as String? ?? '';
        final state = json['principalSubdivision'] as String? ?? '';
        final country = json['countryName'] as String? ?? 'India';
        final bdcPlusCode = json['plusCode'] as String? ?? plusCode;

        String district = '';
        String mandal = '';
        final locInfo = json['localityInfo'] as Map<String, dynamic>?;
        if (locInfo != null) {
          final adminList = locInfo['administrative'] as List<dynamic>? ?? [];
          for (final adm in adminList) {
            final name = adm['name'] as String? ?? '';
            final desc = (adm['description'] as String? ?? '').toLowerCase();
            if (desc.contains('district') || name.toLowerCase().contains('district')) {
              district = name;
            } else if (desc.contains('mandal') || name.toLowerCase().contains('mandal')) {
              mandal = name;
            }
          }
        }

        final titleParts = <String>[];
        if (locality.isNotEmpty) titleParts.add(locality);
        if (mandal.isNotEmpty && !titleParts.contains(mandal) && mandal != locality) titleParts.add(mandal);

        final title = titleParts.isNotEmpty ? titleParts.join(', ') : (city.isNotEmpty ? city : offlineData['title']!);

        final subParts = <String>[];
        if (city.isNotEmpty && !title.contains(city)) subParts.add(city);
        if (district.isNotEmpty && !title.contains(district)) subParts.add(district);
        if (state.isNotEmpty) subParts.add(state);

        final subtitle = subParts.isNotEmpty ? subParts.join(', ') : (offlineData['subtitle'] ?? '');
        final full = '$title, $subtitle, $country • Plus Code: $bdcPlusCode';

        final result = GeocodingResult(
          title: title,
          subtitle: subtitle,
          full: full,
          proximity: 'Exact Mandal & Locality',
          isOnline: true,
          provider: 'BigDataCloud Geocoding',
          locality: locality,
          city: city,
          district: district,
          state: state,
          plusCode: bdcPlusCode,
        );

        _savedPlaces.add({'lat': lat, 'lng': lng, 'result': result});
        _cachedLat = lat;
        _cachedLng = lng;
        _cachedResult = result;
        _lastFetchTime = DateTime.now();
        return result;
      }
    } catch (e) {
      debugPrint('BigDataCloud geocode error: $e');
    }

    // 6. Complete offline fallback
    _cachedLat = lat;
    _cachedLng = lng;
    _cachedResult = offlineResult;
    _lastFetchTime = DateTime.now();
    return offlineResult;
  }
}
