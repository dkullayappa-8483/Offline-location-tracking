import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class OfflineMapService {
  static final OfflineMapService instance = OfflineMapService._init();
  OfflineMapService._init();

  String? _offlineTileDir;

  /// Get local device storage directory for map tiles
  Future<String> getTileDirectoryPath() async {
    if (_offlineTileDir != null) return _offlineTileDir!;
    final appDir = await getApplicationDocumentsDirectory();
    final tilesDir = Directory('${appDir.path}/offline_tiles');
    if (!await tilesDir.exists()) {
      await tilesDir.create(recursive: true);
    }
    _offlineTileDir = tilesDir.path;
    return _offlineTileDir!;
  }

  /// URL template for FlutterMap FileTileProvider: e.g. "/path/to/offline_tiles/{z}/{x}/{y}.png"
  Future<String> getTileUrlTemplate() async {
    final basePath = await getTileDirectoryPath();
    final cleanPath = basePath.replaceAll(r'\', '/');
    return '$cleanPath/{z}/{x}/{y}.png';
  }

  /// Calculate count of offline tiles stored on device and total MB
  Future<Map<String, dynamic>> getStorageStats() async {
    final basePath = await getTileDirectoryPath();
    final dir = Directory(basePath);
    if (!await dir.exists()) {
      return {'count': 0, 'sizeMb': 0.0, 'path': basePath};
    }

    int count = 0;
    int bytes = 0;

    try {
      await for (final file in dir.list(recursive: true, followLinks: false)) {
        if (file is File && file.path.endsWith('.png')) {
          count++;
          bytes += await file.length();
        }
      }
    } catch (e) {
      debugPrint('Error calculating offline storage: $e');
    }

    final double mb = bytes / (1024 * 1024);
    return {
      'count': count,
      'sizeMb': double.parse(mb.toStringAsFixed(1)),
      'path': basePath,
    };
  }

  /// Clear all cached offline map tiles
  Future<void> clearOfflineTiles() async {
    final basePath = await getTileDirectoryPath();
    final dir = Directory(basePath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      await dir.create(recursive: true);
    }
  }

  /// Download a map area for offline use (before going into zero-signal regions)
  Future<void> downloadArea({
    required double centerLat,
    required double centerLng,
    required double radiusKm,
    required int minZoom,
    required int maxZoom,
    required void Function(int done, int total) onProgress,
  }) async {
    // 1 degree latitude ~ 111 km
    final double deltaLat = radiusKm / 111.0;
    final double deltaLng = radiusKm / (111.0 * math.cos(centerLat * math.pi / 180.0)).abs();

    final double minLat = centerLat - deltaLat;
    final double maxLat = centerLat + deltaLat;
    final double minLng = centerLng - deltaLng;
    final double maxLng = centerLng + deltaLng;

    final basePath = await getTileDirectoryPath();
    final httpClient = HttpClient();

    // Calculate list of Slippy Map tiles
    final List<List<int>> tileQueue = [];
    for (int z = minZoom; z <= maxZoom; z++) {
      final p1 = _latLngToTile(maxLat, minLng, z);
      final p2 = _latLngToTile(minLat, maxLng, z);

      final xMin = math.min(p1[0], p2[0]);
      final xMax = math.max(p1[0], p2[0]);
      final yMin = math.min(p1[1], p2[1]);
      final yMax = math.max(p1[1], p2[1]);

      for (int x = xMin; x <= xMax; x++) {
        for (int y = yMin; y <= yMax; y++) {
          tileQueue.add([z, x, y]);
        }
      }
    }

    final total = tileQueue.length;
    int done = 0;

    for (final tile in tileQueue) {
      final z = tile[0];
      final x = tile[1];
      final y = tile[2];

      final file = File('$basePath/$z/$x/$y.png');
      if (await file.exists()) {
        done++;
        onProgress(done, total);
        continue;
      }

      await file.parent.create(recursive: true);

      try {
        final uri = Uri.parse('https://tile.openstreetmap.org/$z/$x/$y.png');
        final req = await httpClient.getUrl(uri);
        req.headers.set('User-Agent', 'OfflineLocationFinder/1.0 (Android)');
        final res = await req.close();
        if (res.statusCode == 200) {
          final bytes = await consolidateHttpClientResponseBytes(res);
          await file.writeAsBytes(bytes);
        }
      } catch (e) {
        debugPrint('Download error tile $z/$x/$y: $e');
      }

      done++;
      onProgress(done, total);
    }

    httpClient.close();
  }

  static List<int> _latLngToTile(double lat, double lon, int zoom) {
    final n = math.pow(2.0, zoom);
    final x = ((lon + 180.0) / 360.0 * n).floor();
    final latRad = lat * math.pi / 180.0;
    final y = ((1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) / 2.0 * n).floor();
    return [x, y];
  }
}
