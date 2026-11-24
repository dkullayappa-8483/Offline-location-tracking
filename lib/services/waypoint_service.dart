import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/waypoint.dart';
import '../utils/trilateration_math.dart';

class WaypointService {
  static final WaypointService instance = WaypointService._init();
  WaypointService._init();

  List<Waypoint> _waypoints = [];
  List<Waypoint> get waypoints => List.unmodifiable(_waypoints);

  Waypoint? _activeTarget;
  Waypoint? get activeTarget => _activeTarget;
  set activeTarget(Waypoint? wp) => _activeTarget = wp;

  Future<void> init() async {
    try {
      final file = await _getStorageFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.isNotEmpty) {
          final List decoded = jsonDecode(content);
          _waypoints = decoded.map((j) => Waypoint.fromJson(j)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error reading offline waypoints: $e');
    }
  }

  Future<Waypoint> saveCurrentLocation({
    required String title,
    required double latitude,
    required double longitude,
    required double altitude,
  }) async {
    final wp = Waypoint(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.isEmpty ? 'Spot #${_waypoints.length + 1}' : title,
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      createdAt: DateTime.now(),
    );

    _waypoints.insert(0, wp);
    _activeTarget = wp;
    await _persist();
    return wp;
  }

  Future<void> deleteWaypoint(String id) async {
    _waypoints.removeWhere((w) => w.id == id);
    if (_activeTarget?.id == id) {
      _activeTarget = _waypoints.isNotEmpty ? _waypoints.first : null;
    }
    await _persist();
  }

  /// Calculates navigation vector (distance in meters and bearing in degrees)
  /// from current GNSS fix to target waypoint with zero internet.
  Map<String, dynamic>? getVectorToTarget(double currentLat, double currentLng) {
    if (_activeTarget == null) return null;

    final distanceMeters = TrilaterationMath.haversineDistance(
      lat1: currentLat,
      lon1: currentLng,
      lat2: _activeTarget!.latitude,
      lon2: _activeTarget!.longitude,
    );

    final bearingDegrees = TrilaterationMath.calculateBearing(
      lat1: currentLat,
      lon1: currentLng,
      lat2: _activeTarget!.latitude,
      lon2: _activeTarget!.longitude,
    );

    final cardinal = TrilaterationMath.bearingToCardinal(bearingDegrees);

    return {
      'target': _activeTarget,
      'distanceMeters': distanceMeters,
      'bearingDegrees': bearingDegrees,
      'cardinal': cardinal,
    };
  }

  Future<File> _getStorageFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/offline_waypoints.json');
  }

  Future<void> _persist() async {
    try {
      final file = await _getStorageFile();
      final data = jsonEncode(_waypoints.map((w) => w.toJson()).toList());
      await file.writeAsString(data);
    } catch (e) {
      debugPrint('Failed to persist offline waypoints: $e');
    }
  }
}
