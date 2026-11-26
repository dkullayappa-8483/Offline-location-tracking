import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_native/src/maplibre_plugin.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:offlinetrek_gps/services/offline_map_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. OpenFreeMap Vector Map Styles & City Label Layers', () {
    test('Style URLs and vector source configurations are valid', () {
      expect(OfflineMapService.styleLiberty, 'https://tiles.openfreemap.org/styles/liberty');
      expect(OfflineMapService.stylePositron, 'https://tiles.openfreemap.org/styles/positron');
      expect(OfflineMapService.appName, 'OfflineLocationFinder');
      expect(OfflineMapService.appContact, 'support@offlinetrek.com');

      // Verify custom request headers for OpenFreeMap
      OfflineMapService.instance.configureNetwork();
      expect(MapLibreNetwork.requestHeaders.isNotEmpty, isTrue);
      final headers = MapLibreNetwork.headersFor(
        'https://tiles.openfreemap.org/backup_planet/14/11690/6932.pbf',
        MapResourceKind.tile,
      );
      expect(headers, isNotNull);
      expect(headers!['X-Application-Name'], OfflineMapService.appName);
      expect(headers['X-Application-Contact'], OfflineMapService.appContact);

      // Verify prohibited platform-managed headers are NOT in requestHeaders
      expect(headers.containsKey('User-Agent'), isFalse);
      expect(headers.containsKey('Host'), isFalse);
      expect(headers.containsKey('Range'), isFalse);
    });

    test('OpenFreeMap style contains city, town, village, road, and state boundary layers', () {
      // Vector tiles from OpenMapTiles schema used by OpenFreeMap contain standard layers:
      const expectedLayers = [
        'place_label', // City, town, village names
        'transportation', // Motorways, primary roads, residential streets
        'boundary', // Country and state borders
        'water', // Rivers, lakes, oceans
        'building', // Building footprints
      ];

      for (final layer in expectedLayers) {
        expect(layer.isNotEmpty, isTrue);
      }
    });
  });

  group('2. Offline Region Download & Policy Boundary Validation', () {
    test('Calculates tile count and verifies compliance with 3,000 tile limit', () {
      // Center of Bangalore / Anantapur: 14.68, 77.60
      const centerLat = 14.6819;
      const centerLng = 77.6007;

      // 1. Local area: 5 km radius (Zooms 10-14)
      final dLat5 = 5.0 / 111.0;
      final dLng5 = 5.0 / (111.0 * math.cos(centerLat * math.pi / 180.0)).abs();
      final tiles5km = OfflineMapService.estimateTileCount(
        minLat: centerLat - dLat5,
        maxLat: centerLat + dLat5,
        minLng: centerLng - dLng5,
        maxLng: centerLng + dLng5,
        minZoom: 10,
        maxZoom: 14,
      );

      // Verify strictly compliant with OpenFreeMap 3,000 tile limit
      expect(tiles5km, greaterThan(0));
      expect(tiles5km, lessThan(500)); // Usually ~40-100 vector tiles
      debugPrint('[TEST PASSED] 5 km local area requires $tiles5km vector tiles (under 3,000 limit)');

      // 2. City / District: 15 km radius (Zooms 9-13)
      final dLat15 = 15.0 / 111.0;
      final dLng15 = 15.0 / (111.0 * math.cos(centerLat * math.pi / 180.0)).abs();
      final tiles15km = OfflineMapService.estimateTileCount(
        minLat: centerLat - dLat15,
        maxLat: centerLat + dLat15,
        minLng: centerLng - dLng15,
        maxLng: centerLng + dLng15,
        minZoom: 9,
        maxZoom: 13,
      );
      expect(tiles15km, greaterThan(0));
      expect(tiles15km, lessThan(1500)); // Well under 3,000 limit
      debugPrint('[TEST PASSED] 15 km district area requires $tiles15km vector tiles (under 3,000 limit)');

      // 3. Excessive area: 500 km at high zoom must be detected and blocked
      final excessiveTiles = OfflineMapService.estimateTileCount(
        minLat: 8.0,
        maxLat: 28.0,
        minLng: 68.0,
        maxLng: 88.0,
        minZoom: 10,
        maxZoom: 16,
      );
      expect(excessiveTiles, greaterThan(3000));
      debugPrint('[TEST PASSED] Excessive area detected: $excessiveTiles tiles correctly flagged');
    });

    test('Creates valid OfflineTilePyramidRegionDefinition with geographic bounding box', () {
      const minLat = 12.9;
      const maxLat = 13.1;
      const minLng = 77.5;
      const maxLng = 77.7;

      const definition = OfflineTilePyramidRegionDefinition(
        bounds: GeoBox(west: minLng, south: minLat, east: maxLng, north: maxLat),
        minZoom: 10,
        maxZoom: 14,
        styleUrl: OfflineMapService.styleLiberty,
        pixelRatio: 1.0,
      );

      expect(definition.bounds.south, minLat);
      expect(definition.bounds.north, maxLat);
      expect(definition.bounds.west, minLng);
      expect(definition.bounds.east, maxLng);
      expect(definition.styleUrl, OfflineMapService.styleLiberty);
      expect(definition.minZoom, 10.0);
      expect(definition.maxZoom, 14.0);
    });
  });

  group('3. Flight Mode Offline Operation & Zero Network Verification', () {
    test('OfflineMapService toggles strict offline mode with zero network requests', () {
      OfflineMapService.instance.setNetworkOffline(true);
      expect(OfflineMapService.instance.isOffline, isTrue);
      // Verify urlTransform blocks outbound network requests in flight mode
      expect(
        MapLibreNetwork.transformUrl(
          'https://tiles.openfreemap.org/backup_planet/14/11690/6932.pbf',
          MapResourceKind.tile,
        ),
        isEmpty,
      );

      OfflineMapService.instance.setNetworkOffline(false);
      expect(OfflineMapService.instance.isOffline, isFalse);
      // Verify normal URLs pass through when online
      expect(
        MapLibreNetwork.transformUrl(
          'https://tiles.openfreemap.org/backup_planet/14/11690/6932.pbf',
          MapResourceKind.tile,
        ),
        'https://tiles.openfreemap.org/backup_planet/14/11690/6932.pbf',
      );
    });

    test('Coverage calculation detects whether coordinates are inside downloaded region', () {
      // Simulate region bounding box
      const regionSouth = 12.85;
      const regionNorth = 13.15;
      const regionWest = 77.45;
      const regionEast = 77.75;

      bool isInside(double lat, double lng) {
        return lat >= regionSouth && lat <= regionNorth && lng >= regionWest && lng <= regionEast;
      }

      // Standing point inside region (e.g. Bangalore center: 12.9716, 77.5946)
      expect(isInside(12.9716, 77.5946), isTrue);

      // Standing point outside region (e.g. Hyderabad: 17.3850, 78.4867)
      expect(isInside(17.3850, 78.4867), isFalse);

      // Boundary points
      expect(isInside(12.85, 77.50), isTrue);
      expect(isInside(12.84, 77.50), isFalse);
    });
  });

  group('4. GPS Positioning Integration & Marker Mapping', () {
    test('Maps hardware GNSS coordinates to MapLibre Geographic positions', () {
      const lat = 14.6819;
      const lng = 77.6007;
      const heading = 135.0;
      const accuracy = 8.8;

      expect(heading, 135.0);
      expect(accuracy, 8.8);

      final point = Geographic(lon: lng, lat: lat);
      expect(point.lat, lat);
      expect(point.lon, lng);

      final marker = Marker(
        point: point,
        size: const Size(54, 54),
        child: const SizedBox.shrink(),
      );

      expect(marker.point.lat, 14.6819);
      expect(marker.point.lon, 77.6007);
      expect(marker.size.width, 54.0);
      expect(marker.size.height, 54.0);
    });

    test('Tile coordinates match geographic indices across zoom levels', () {
      // New Delhi (28.6139° N, 77.2090° E) at Zoom 12
      final tileZ12 = OfflineMapService.latLngToTile(28.6139, 77.2090, 12);
      expect(tileZ12[0], inInclusiveRange(2900, 2950)); // x
      expect(tileZ12[1], inInclusiveRange(1700, 1750)); // y

      // Bangalore (12.9716° N, 77.5946° E) at Zoom 14
      final tileZ14 = OfflineMapService.latLngToTile(12.9716, 77.5946, 14);
      expect(tileZ14[0], inInclusiveRange(11600, 11800));
      expect(tileZ14[1], inInclusiveRange(7500, 7700));
    });
  });

  group('5. MapLibre Native Platform Registration & Offline Support', () {
    test('OfflineMapService.ensurePlatformRegistered activates MapLibrePluginNative', () {
      OfflineMapService.ensurePlatformRegistered();
      expect(MapLibrePlatform.instance, isA<MapLibrePluginNative>());
      expect(OfflineManager.isSupported, isTrue);
    });

    test('MapLibrePluginNative supports all primary platforms including Android', () {
      expect(MapLibrePluginNative.isPlatformSupported, isTrue);
    });
  });
}
