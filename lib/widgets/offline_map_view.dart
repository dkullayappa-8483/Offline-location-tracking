import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../services/geocoding_service.dart';
import '../services/offline_map_service.dart';

class OfflineMapView extends StatefulWidget {
  final double latitude;
  final double longitude;
  final double heading;
  final double accuracy;
  final bool autoFollow;
  final String locationTitle;
  final bool isOnline;

  const OfflineMapView({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.heading,
    required this.accuracy,
    this.autoFollow = true,
    this.locationTitle = '',
    this.isOnline = false,
  });

  @override
  State<OfflineMapView> createState() => _OfflineMapViewState();
}

class _OfflineMapViewState extends State<OfflineMapView> {
  final MapController _mapController = MapController();
  String? _tileUrlTemplate;
  bool _isLoadingTiles = true;
  bool _isOnlineActive = false;
  bool _hasLocalTiles = false;
  Timer? _netCheckTimer;

  @override
  void initState() {
    super.initState();
    _isOnlineActive = widget.isOnline;
    _initTiles();
    _checkConnectivity();
    _netCheckTimer = Timer.periodic(const Duration(seconds: 10), (_) => _checkConnectivity());
  }

  @override
  void dispose() {
    _netCheckTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkConnectivity() async {
    try {
      final online = await GeocodingService.instance.checkInternet();
      if (mounted && online != _isOnlineActive) {
        setState(() => _isOnlineActive = online);
      }
    } catch (_) {}
  }

  Future<void> _initTiles() async {
    try {
      final stats = await OfflineMapService.instance.getStorageStats();
      final hasTiles = ((stats['count'] as int?) ?? 0) > 0;
      final template = await OfflineMapService.instance.getTileUrlTemplate();
      if (mounted) {
        setState(() {
          _hasLocalTiles = hasTiles;
          _tileUrlTemplate = template;
          _isLoadingTiles = false;
        });
      }
    } catch (e) {
      debugPrint('Error initializing map tiles: $e');
      if (mounted) {
        setState(() => _isLoadingTiles = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant OfflineMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOnline != oldWidget.isOnline) {
      _isOnlineActive = widget.isOnline;
    }
    if (widget.autoFollow &&
        (widget.latitude != oldWidget.latitude || widget.longitude != oldWidget.longitude)) {
      _mapController.move(
        LatLng(widget.latitude, widget.longitude),
        _mapController.camera.zoom,
      );
    }
  }

  void _recenter() {
    _mapController.move(LatLng(widget.latitude, widget.longitude), 16.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingTiles) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
      );
    }

    final userLatLng = LatLng(widget.latitude, widget.longitude);

    return Stack(
      children: [
        // 1. Core Map View
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: userLatLng,
            initialZoom: 15.5,
            minZoom: 3.0,
            maxZoom: 18.0,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
          ),
          children: [
            // A. Topographical coordinate grid (fallback background)
            const _OfflineGridBackground(),

            // B. If Online: Stream live OpenStreetMap tiles directly
            if (_isOnlineActive)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.offlinetrek.gps_tracker',
                maxZoom: 18,
                minZoom: 3,
                errorTileCallback: (tile, error, stackTrace) {},
              )
            // C. If Offline: Use pre-downloaded local device storage tiles (ONLY if tiles exist on disk)
            else if (_hasLocalTiles && _tileUrlTemplate != null)
              TileLayer(
                urlTemplate: _tileUrlTemplate!,
                tileProvider: FileTileProvider(),
                maxZoom: 18,
                minZoom: 3,
                errorTileCallback: (tile, error, stackTrace) {},
              ),

            // D. Accuracy Circle (visualizing precision radius in meters)
            CircleLayer(
              circles: [
                CircleMarker(
                  point: userLatLng,
                  radius: math.max(12.0, math.min(60.0, widget.accuracy)),
                  useRadiusInMeter: false,
                  color: const Color(0xFF00E5FF).withOpacity(0.12),
                  borderColor: const Color(0xFF00E5FF).withOpacity(0.4),
                  borderStrokeWidth: 1.5,
                ),
              ],
            ),

            // E. Glowing Position Marker: EXACT POINT WHERE WE STAND
            MarkerLayer(
              markers: [
                Marker(
                  point: userLatLng,
                  width: 54,
                  height: 54,
                  child: _StandingLocationPin(
                    heading: widget.heading,
                    accuracy: widget.accuracy,
                  ),
                ),
              ],
            ),
          ],
        ),

        // 2. Map Floating Tactical Controls (Zoom In, Zoom Out, Recenter)
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              _MapMiniButton(
                icon: Icons.add,
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom + 1,
                ),
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.remove,
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom - 1,
                ),
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.my_location,
                color: const Color(0xFF00E5FF),
                onPressed: _recenter,
              ),
            ],
          ),
        ),

        // 3. Top-Left Status Pill (Shows current place name & Online/Offline mode)
        Positioned(
          left: 12,
          top: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF080D14).withOpacity(0.92),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _isOnlineActive
                    ? const Color(0xFF00E676).withOpacity(0.8)
                    : const Color(0xFF00E5FF).withOpacity(0.8),
              ),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 6),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isOnlineActive ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.locationTitle.isNotEmpty
                      ? widget.locationTitle
                      : (_isOnlineActive ? 'LIVE MAP' : 'OFFLINE GNSS MAP'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: _isOnlineActive
                        ? const Color(0xFF00E676).withOpacity(0.2)
                        : const Color(0xFF00E5FF).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _isOnlineActive ? 'ONLINE' : 'OFFLINE',
                    style: TextStyle(
                      color: _isOnlineActive ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 4. Bottom-Left Latitude / Longitude Overlay Pill
        Positioned(
          left: 12,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: Text(
              '${widget.latitude.toStringAsFixed(5)}°, ${widget.longitude.toStringAsFixed(5)}°',
              style: const TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 10,
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Standalone visualizer pin marking the user's exact physical standing position
class _StandingLocationPin extends StatefulWidget {
  final double heading;
  final double accuracy;

  const _StandingLocationPin({
    required this.heading,
    required this.accuracy,
  });

  @override
  State<_StandingLocationPin> createState() => _StandingLocationPinState();
}

class _StandingLocationPinState extends State<_StandingLocationPin>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        final scale = 1.0 + (_animController.value * 0.35);
        final opacity = (1.0 - _animController.value).clamp(0.0, 1.0);

        return Stack(
          alignment: Alignment.center,
          children: [
            // Outer radar pulse
            Transform.scale(
              scale: scale,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF00E5FF).withOpacity(opacity * 0.7),
                    width: 2,
                  ),
                ),
              ),
            ),

            // Heading direction cone
            if (widget.heading > 0)
              Transform.rotate(
                angle: (widget.heading * math.pi) / 180.0,
                child: CustomPaint(
                  size: const Size(50, 50),
                  painter: _HeadingConePainter(),
                ),
              ),

            // Central beacon core
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00E5FF),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00E5FF).withOpacity(0.8),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HeadingConePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF00E5FF).withOpacity(0.55),
          const Color(0xFF00E5FF).withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final path = Path()
      ..moveTo(size.width / 2, size.height / 2)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: 24,
        ),
        -math.pi / 2 - 0.5,
        1.0,
        false,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fallback tactical coordinate grid when offline without cached tiles
class _OfflineGridBackground extends StatelessWidget {
  const _OfflineGridBackground();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridBackgroundPainter(),
      child: Container(),
    );
  }
}

class _GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0D1520);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF1E2D42).withOpacity(0.4)
      ..strokeWidth = 1.0;

    const step = 40.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MapMiniButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  const _MapMiniButton({
    required this.icon,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F1722).withOpacity(0.9),
      borderRadius: BorderRadius.circular(10),
      elevation: 4,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Icon(icon, color: color ?? Colors.white70, size: 20),
        ),
      ),
    );
  }
}
