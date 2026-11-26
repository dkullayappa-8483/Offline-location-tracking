import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_native/src/maplibre_plugin.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart' show MapLibrePlatform;

class VectorDownloadProgressInfo {
  final int completedResources;
  final int totalResources;
  final int completedTiles;
  final int totalTiles;
  final double sizeMb;
  final double progressPercent;
  final bool isCompleted;

  const VectorDownloadProgressInfo({
    required this.completedResources,
    required this.totalResources,
    required this.completedTiles,
    required this.totalTiles,
    required this.sizeMb,
    required this.progressPercent,
    required this.isCompleted,
  });
}

class OfflineMapService {
  static final OfflineMapService instance = OfflineMapService._init();
  OfflineMapService._init() {
    configureNetwork();
  }

  static const String styleLiberty = 'https://tiles.openfreemap.org/styles/liberty';
  static const String stylePositron = 'https://tiles.openfreemap.org/styles/positron';
  static const String appUserAgent = 'OfflineLocationFinder/1.0 (Android; contact: support@offlinetrek.com)';

  static bool _nativePlatformRegistered = false;

  /// Ensures MapLibre native platform is registered before accessing platform services
  static void ensurePlatformRegistered() {
    if (_nativePlatformRegistered) return;
    try {
      if (!OfflineManager.isSupported) {
        MapLibrePluginNative.registerWith();
      }
      _nativePlatformRegistered = true;
      debugPrint('[OfflineMapService] Native platform initialized. OfflineManager.isSupported: ${OfflineManager.isSupported}');
    } catch (e, st) {
      debugPrint('[OfflineMapService] Error during MapLibrePluginNative.registerWith: $e\n$st');
    }
  }

  OfflineManager? _offlineManager;
  StreamSubscription<DownloadProgress>? _activeDownloadSub;

  /// Configure MapLibre network headers to identify application to OpenFreeMap
  void configureNetwork() {
    ensurePlatformRegistered();
    MapLibreNetwork.requestHeaders = [
      const RequestHeaders(
        {
          'User-Agent': appUserAgent,
          'X-Application-Name': 'OfflineLocationFinder',
          'X-Application-Contact': 'support@offlinetrek.com',
        },
        url: 'https://*.openfreemap.org/**',
      ),
    ];
  }

  /// Get or initialize the native MapLibre OfflineManager instance safely
  Future<OfflineManager> getOfflineManager() async {
    if (_offlineManager != null) return _offlineManager!;

    ensurePlatformRegistered();

    if (!OfflineManager.isSupported) {
      final details = 'MapLibre OfflineManager is not supported on this platform.\n'
          'Operating System: ${Platform.operatingSystem}\n'
          'kIsWeb: $kIsWeb\n'
          'defaultTargetPlatform: $defaultTargetPlatform\n'
          'Active MapLibrePlatform instance: ${MapLibrePlatform.instance.runtimeType}';
      debugPrint('[OfflineMapService] $details');
      throw UnsupportedError(details);
    }

    try {
      debugPrint('[OfflineMapService] Creating native OfflineManager instance...');
      _offlineManager = await OfflineManager.createInstance();
      debugPrint('[OfflineMapService] OfflineManager successfully initialized: $_offlineManager');
      return _offlineManager!;
    } catch (e, st) {
      debugPrint('[OfflineMapService] Failed to initialize OfflineManager: $e\n$st');
      throw Exception('MapLibre OfflineManager initialization failed: $e');
    }
  }

  bool _isOffline = false;
  bool get isOffline => _isOffline;

  /// Set the global map network mode
  void setNetworkOffline(bool offline) {
    _isOffline = offline;
    if (offline) {
      // Transform all external URLs to empty string to prevent network calls in Flight Mode
      MapLibreNetwork.urlTransform = (url, kind) => '';
    } else {
      MapLibreNetwork.urlTransform = null;
    }
    debugPrint('[OfflineMapService] Offline mode set to: $offline (urlTransform: ${offline ? "blocked" : "passthrough"})');
  }

  /// Pre-flight estimation of vector tile count for a bounding box
  /// Ensures downloads strictly comply with OpenFreeMap terms (maximum 3,000 tiles per download)
  static int estimateTileCount({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required int minZoom,
    required int maxZoom,
  }) {
    int total = 0;
    for (int z = minZoom; z <= maxZoom; z++) {
      final p1 = latLngToTile(maxLat, minLng, z);
      final p2 = latLngToTile(minLat, maxLng, z);
      final xMin = math.min(p1[0], p2[0]);
      final xMax = math.max(p1[0], p2[0]);
      final yMin = math.min(p1[1], p2[1]);
      final yMax = math.max(p1[1], p2[1]);
      total += (xMax - xMin + 1) * (yMax - yMin + 1);
    }
    return total;
  }

  static List<int> latLngToTile(double lat, double lon, int zoom) {
    final n = math.pow(2.0, zoom);
    final x = ((lon + 180.0) / 360.0 * n).floor();
    final latRad = lat * math.pi / 180.0;
    final y = ((1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) / 2.0 * n).floor();
    return [x, y];
  }

  /// Cancel any active background downloading stream
  void cancelActiveDownload() {
    _activeDownloadSub?.cancel();
    _activeDownloadSub = null;
    debugPrint('[OfflineMapService] Active offline download cancelled');
  }

  /// Download an offline vector map region around coordinates
  Future<DownloadProgress> downloadArea({
    required double centerLat,
    required double centerLng,
    required double radiusKm,
    required int minZoom,
    required int maxZoom,
    required String name,
    String styleUrl = styleLiberty,
    required void Function(VectorDownloadProgressInfo progress) onProgress,
  }) async {
    // 1 degree latitude ~ 111 km
    final double deltaLat = radiusKm / 111.0;
    final double deltaLng = radiusKm / (111.0 * math.cos(centerLat * math.pi / 180.0)).abs();

    return await downloadBoundingBox(
      minLat: centerLat - deltaLat,
      maxLat: centerLat + deltaLat,
      minLng: centerLng - deltaLng,
      maxLng: centerLng + deltaLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
      name: name,
      styleUrl: styleUrl,
      onProgress: onProgress,
    );
  }

  /// Download an offline vector map region within a bounding box
  Future<DownloadProgress> downloadBoundingBox({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required int minZoom,
    required int maxZoom,
    required String name,
    String styleUrl = styleLiberty,
    required void Function(VectorDownloadProgressInfo progress) onProgress,
  }) async {
    final estimatedTiles = estimateTileCount(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );

    // Strictly enforce OpenFreeMap terms: Maximum 3,000 tiles per download
    if (estimatedTiles > 3000) {
      throw Exception(
        'Selected area estimated at ~$estimatedTiles tiles, which exceeds OpenFreeMap limit of 3,000 tiles. Please select a smaller radius.',
      );
    }

    final manager = await getOfflineManager();

    // Ensure network mode is online for downloading
    setNetworkOffline(false);

    final definition = OfflineTilePyramidRegionDefinition(
      bounds: GeoBox(west: minLng, south: minLat, east: maxLng, north: maxLat),
      minZoom: minZoom.toDouble(),
      maxZoom: maxZoom.toDouble(),
      styleUrl: styleUrl,
      pixelRatio: 1.0,
    );

    final completer = Completer<DownloadProgress>();
    final stream = manager.downloadRegion(
      definition: definition,
      metadata: {
        'name': name,
        'createdAt': DateTime.now().toIso8601String(),
        'minZoom': minZoom,
        'maxZoom': maxZoom,
        'styleUrl': styleUrl,
        'minLat': minLat,
        'maxLat': maxLat,
        'minLng': minLng,
        'maxLng': maxLng,
      },
    );

    _activeDownloadSub?.cancel();
    _activeDownloadSub = stream.listen(
      (progress) {
        final status = progress.status;
        final sizeMb = status.completedResourceSize / (1024 * 1024);
        final pct = (status.progress ?? 0.0) * 100.0;

        onProgress(VectorDownloadProgressInfo(
          completedResources: status.completedResourceCount,
          totalResources: status.requiredResourceCountIsPrecise ? status.requiredResourceCount : math.max(status.requiredResourceCount, status.completedResourceCount),
          completedTiles: status.completedTileCount,
          totalTiles: status.requiredResourceCountIsPrecise ? status.requiredTileCount : math.max(status.requiredTileCount, status.completedTileCount),
          sizeMb: double.parse(sizeMb.toStringAsFixed(2)),
          progressPercent: double.parse(pct.toStringAsFixed(1)),
          isCompleted: progress.downloadCompleted,
        ));

        // Strictly enforce OpenFreeMap terms: Maximum 50 MB per download
        if (status.completedResourceSize > 50 * 1024 * 1024) {
          _activeDownloadSub?.cancel();
          manager.deleteRegion(regionId: progress.region.id);
          if (!completer.isCompleted) {
            completer.completeError(
              Exception('Download exceeded OpenFreeMap maximum 50 MB limit. Region removed to prevent quota violation.'),
            );
          }
          return;
        }

        if (progress.downloadCompleted) {
          if (!completer.isCompleted) {
            completer.complete(progress);
          }
        }
      },
      onError: (err) {
        if (!completer.isCompleted) {
          completer.completeError(err);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.completeError(Exception('Offline download stream closed unexpectedly.'));
        }
      },
      cancelOnError: true,
    );

    final result = await completer.future;

    // Verify region exists in database
    final savedRegion = await manager.getOfflineRegion(regionId: result.region.id);
    if (savedRegion == null) {
      throw Exception('Failed to verify saved offline region in database.');
    }

    debugPrint('[OfflineMapService] Successfully downloaded and verified region: ${result.region.id} ($name)');
    return result;
  }

  /// Get storage stats and list of all downloaded offline vector packs
  Future<Map<String, dynamic>> getStorageStats() async {
    try {
      final manager = await getOfflineManager();
      final regions = await manager.listOfflineRegions();
      int totalTiles = 0;
      int totalBytes = 0;
      final regionList = <Map<String, dynamic>>[];

      for (final r in regions) {
        try {
          final status = await manager.getRegionStatus(regionId: r.id);
          totalTiles += status.completedTileCount;
          totalBytes += status.completedResourceSize;
          regionList.add({
            'id': r.id,
            'name': r.metadata['name'] ?? 'Region #${r.id}',
            'tiles': status.completedTileCount,
            'resources': status.completedResourceCount,
            'sizeMb': (status.completedResourceSize / (1024 * 1024)).toStringAsFixed(1),
            'complete': status.complete,
            'minLat': r.metadata['minLat'],
            'maxLat': r.metadata['maxLat'],
            'minLng': r.metadata['minLng'],
            'maxLng': r.metadata['maxLng'],
          });
        } catch (_) {}
      }

      final double mb = totalBytes / (1024 * 1024);
      return {
        'count': totalTiles,
        'sizeMb': double.parse(mb.toStringAsFixed(1)),
        'regionsCount': regions.length,
        'regions': regionList,
      };
    } catch (e) {
      debugPrint('[OfflineMapService] Error querying storage stats: $e');
      return {'count': 0, 'sizeMb': 0.0, 'regionsCount': 0, 'regions': <Map<String, dynamic>>[]};
    }
  }

  /// Delete an offline region by its ID
  Future<void> deleteRegion(int regionId) async {
    try {
      final manager = await getOfflineManager();
      await manager.deleteRegion(regionId: regionId);
      debugPrint('[OfflineMapService] Deleted region: $regionId');
    } catch (e) {
      debugPrint('[OfflineMapService] Error deleting region $regionId: $e');
    }
  }

  /// Clear all offline regions
  Future<void> clearAllOfflineRegions() async {
    try {
      final manager = await getOfflineManager();
      await manager.resetDatabase();
      debugPrint('[OfflineMapService] Reset offline database');
    } catch (e) {
      debugPrint('[OfflineMapService] Failed to reset database: $e');
    }
  }

  /// Check whether the specified coordinates are covered by any downloaded offline region
  Future<bool> hasCoverageFor(double lat, double lng) async {
    try {
      final manager = await getOfflineManager();
      final regions = await manager.listOfflineRegions();
      for (final r in regions) {
        final b = r.definition.bounds;
        if (lat >= b.south && lat <= b.north && lng >= b.west && lng <= b.east) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }
}
