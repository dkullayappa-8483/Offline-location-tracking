import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../utils/offline_geocoder.dart';

class GeocodingResult {
  final String title;
  final String subtitle;
  final String full;
  final String proximity;
  final bool isOnline;
  final String provider;

  const GeocodingResult({
    required this.title,
    required this.subtitle,
    required this.full,
    required this.proximity,
    required this.isOnline,
    required this.provider,
  });

  factory GeocodingResult.offline(Map<String, String> data) {
    return GeocodingResult(
      title: data['title'] ?? 'Standing Location',
      subtitle: data['subtitle'] ?? 'Offline Region',
      full: data['full'] ?? 'Offline Coordinates',
      proximity: data['proximity'] ?? 'Calculated via Satellites',
      isOnline: false,
      provider: '100% Offline Geodetic Solver',
    );
  }
}

/// Hybrid Geocoding Service:
/// - If Network is available: Queries high-speed BigDataCloud & OpenStreetMap
///   APIs to resolve exact village, mandal, town, district, and street.
/// - If Offline: Falls back instantly to built-in OfflineGeocoder mathematical spatial database.
class GeocodingService {
  static final GeocodingService instance = GeocodingService._init();
  GeocodingService._init();

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4);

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

  /// Resolve human-readable location names (Online when connected, Offline when in zero-signal)
  Future<GeocodingResult> resolveLocation(double lat, double lng) async {
    // 1. Check cache (if moved less than 15 meters and within 15 seconds)
    if (_cachedLat != null && _cachedLng != null && _cachedResult != null && _lastFetchTime != null) {
      final dLat = (lat - _cachedLat!).abs();
      final dLng = (lng - _cachedLng!).abs();
      final elapsed = DateTime.now().difference(_lastFetchTime!);
      if (dLat < 0.00015 && dLng < 0.00015 && elapsed.inSeconds < 15) {
        return _cachedResult!;
      }
    }

    // 2. Prepare pure offline fallback
    final offlineData = OfflineGeocoder.lookup(lat, lng);
    final offlineResult = GeocodingResult.offline(offlineData);

    // 3. Check for active network connection
    final hasInternet = await checkInternet();
    if (!hasInternet) {
      _cachedLat = lat;
      _cachedLng = lng;
      _cachedResult = offlineResult;
      _lastFetchTime = DateTime.now();
      return offlineResult;
    }

    // 4. Primary Online Geocoder: BigDataCloud Reverse Geocode Client API (ultra-fast, exact village/mandal/district)
    try {
      final bdcUri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=en',
      );
      final req = await _client.getUrl(bdcUri).timeout(const Duration(seconds: 3));
      final resp = await req.close().timeout(const Duration(seconds: 3));

      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;

        final locality = json['locality'] as String? ?? '';
        final city = json['city'] as String? ?? '';
        final state = json['principalSubdivision'] as String? ?? '';
        final country = json['countryName'] as String? ?? 'India';

        // Extract district from administrative levels
        String district = '';
        final locInfo = json['localityInfo'] as Map<String, dynamic>?;
        if (locInfo != null) {
          final adminList = locInfo['administrative'] as List<dynamic>? ?? [];
          for (final adm in adminList) {
            final name = adm['name'] as String? ?? '';
            final desc = (adm['description'] as String? ?? '').toLowerCase();
            if (desc.contains('district') || name.toLowerCase().contains('district')) {
              district = name;
              break;
            }
          }
        }

        String title = locality.isNotEmpty ? locality : (city.isNotEmpty ? city : offlineData['title']!);
        String subtitleParts = '';
        final parts = <String>[];
        if (district.isNotEmpty && !title.contains(district)) parts.add(district);
        if (state.isNotEmpty) parts.add(state);
        if (country.isNotEmpty) parts.add(country);
        subtitleParts = parts.join(', ');

        final onlineResult = GeocodingResult(
          title: title,
          subtitle: subtitleParts.isNotEmpty ? subtitleParts : (offlineData['subtitle'] ?? ''),
          full: '$title, $subtitleParts',
          proximity: 'Exact Locality (Live Network Fix)',
          isOnline: true,
          provider: 'High-Precision Live Geocoding',
        );

        _cachedLat = lat;
        _cachedLng = lng;
        _cachedResult = onlineResult;
        _lastFetchTime = DateTime.now();
        return onlineResult;
      }
    } catch (e) {
      debugPrint('BigDataCloud geocode fallback to OSM: $e');
    }

    // 5. Secondary Online Geocoder: OpenStreetMap Nominatim
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json&addressdetails=1&zoom=18',
      );
      final request = await _client.getUrl(uri).timeout(const Duration(seconds: 3));
      request.headers.set('User-Agent', 'OfflineLocationGPS/1.0 (Mobile GNSS Finder)');
      request.headers.set('Accept', 'application/json');

      final response = await request.close().timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;
        final address = json['address'] as Map<String, dynamic>?;

        if (address != null) {
          final road = address['road'] ?? address['pedestrian'] ?? address['path'] ?? '';
          final suburb = address['suburb'] ?? address['neighbourhood'] ?? address['residential'] ?? '';
          final village = address['village'] ?? address['hamlet'] ?? address['town'] ?? '';
          final city = address['city'] ?? address['district'] ?? address['county'] ?? offlineData['title'] ?? '';
          final state = address['state'] ?? offlineData['subtitle'] ?? '';
          final country = address['country'] ?? 'India';

          String title = '';
          if (road.isNotEmpty && suburb.isNotEmpty) {
            title = '$road, $suburb';
          } else if (road.isNotEmpty) {
            title = road;
          } else if (suburb.isNotEmpty) {
            title = suburb;
          } else if (village.isNotEmpty) {
            title = village;
          } else {
            title = city.isNotEmpty ? city : (offlineData['title'] ?? 'Standing Location');
          }

          final parts = <String>[];
          if (city.isNotEmpty && !title.contains(city)) parts.add(city);
          if (state.isNotEmpty) parts.add(state);
          if (country.isNotEmpty) parts.add(country);
          final subtitle = parts.join(', ');

          final onlineResult = GeocodingResult(
            title: title,
            subtitle: subtitle.isNotEmpty ? subtitle : (offlineData['subtitle'] ?? ''),
            full: json['display_name'] ?? '$title, $subtitle',
            proximity: 'Exact Street Address (OSM)',
            isOnline: true,
            provider: 'OpenStreetMap Reverse Geocoding',
          );

          _cachedLat = lat;
          _cachedLng = lng;
          _cachedResult = onlineResult;
          _lastFetchTime = DateTime.now();
          return onlineResult;
        }
      }
    } catch (e) {
      debugPrint('OSM geocoding fallback to offline engine: $e');
    }

    // 6. Complete offline fallback
    _cachedLat = lat;
    _cachedLng = lng;
    _cachedResult = offlineResult;
    _lastFetchTime = DateTime.now();
    return offlineResult;
  }
}
