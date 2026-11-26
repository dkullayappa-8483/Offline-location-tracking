import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart';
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
  MapController? _mapController;
  bool _isOnlineActive = true;
  bool _hasCoverageAtLocation = false;
  int _styleIndex = 0; // 0: OpenFreeMap Liberty (Vector), 1: OpenFreeMap Positron (Vector)
  Timer? _netCheckTimer;

  static const List<Map<String, String>> _vectorStyles = [
    {
      'name': 'OpenFreeMap Liberty',
      'url': OfflineMapService.styleLiberty,
      'label': 'LIBERTY VECTOR',
    },
    {
      'name': 'OpenFreeMap Positron',
      'url': OfflineMapService.stylePositron,
      'label': 'POSITRON VECTOR',
    },
  ];

  @override
  void initState() {
    super.initState();
    _isOnlineActive = widget.isOnline;
    OfflineMapService.instance.setNetworkOffline(!_isOnlineActive);
    _checkCoverage();
    _checkConnectivity();
    _netCheckTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      _checkConnectivity();
      _checkCoverage();
    });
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
        setState(() {
          _isOnlineActive = online;
        });
        OfflineMapService.instance.setNetworkOffline(!online);
      }
    } catch (_) {}
  }

  Future<void> _checkCoverage() async {
    try {
      final covered = await OfflineMapService.instance.hasCoverageFor(
        widget.latitude,
        widget.longitude,
      );
      if (mounted && covered != _hasCoverageAtLocation) {
        setState(() => _hasCoverageAtLocation = covered);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant OfflineMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOnline != oldWidget.isOnline) {
      _isOnlineActive = widget.isOnline;
      OfflineMapService.instance.setNetworkOffline(!_isOnlineActive);
      _checkCoverage();
    }

    if (widget.latitude != oldWidget.latitude || widget.longitude != oldWidget.longitude) {
      _checkCoverage();

      if (widget.autoFollow && _mapController != null) {
        final dLat = (widget.latitude - oldWidget.latitude).abs();
        final dLng = (widget.longitude - oldWidget.longitude).abs();
        if (dLat > 0.00003 || dLng > 0.00003) {
          try {
            _mapController!.animateCamera(
              CameraUpdate.position(
                center: Geographic(lon: widget.longitude, lat: widget.latitude),
              ),
            );
          } catch (_) {}
        }
      }
    }
  }

  void _recenter() {
    try {
      _mapController?.animateCamera(
        CameraUpdate.position(
          center: Geographic(lon: widget.longitude, lat: widget.latitude),
          zoom: 15.5,
        ),
      );
    } catch (_) {}
  }

  void _zoomIn() {
    try {
      final currentZoom = _mapController?.camera?.zoom ?? 15.0;
      _mapController?.animateCamera(
        CameraUpdate.position(zoom: currentZoom + 1.0),
      );
    } catch (_) {}
  }

  void _zoomOut() {
    try {
      final currentZoom = _mapController?.camera?.zoom ?? 15.0;
      _mapController?.animateCamera(
        CameraUpdate.position(zoom: currentZoom - 1.0),
      );
    } catch (_) {}
  }

  void _viewIndiaOverview() {
    try {
      _mapController?.animateCamera(
        CameraUpdate.position(
          center: const Geographic(lon: 82.0, lat: 22.5),
          zoom: 4.8,
        ),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 1400),
          backgroundColor: Color(0xFF131B26),
          content: Text(
            'Whole India Vector Overview (Zoom 4.8)',
            style: TextStyle(color: Color(0xFFFF9100), fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (_) {}
  }

  void _toggleStyle() {
    setState(() {
      _styleIndex = (_styleIndex + 1) % _vectorStyles.length;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1400),
        backgroundColor: const Color(0xFF131B26),
        content: Text(
          'Vector Style: ${_vectorStyles[_styleIndex]['name']}',
          style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _toggleOnlineOffline() {
    setState(() {
      _isOnlineActive = !_isOnlineActive;
    });
    OfflineMapService.instance.setNetworkOffline(!_isOnlineActive);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1400),
        backgroundColor: const Color(0xFF131B26),
        content: Text(
          _isOnlineActive
              ? 'Map Mode: ONLINE (OpenFreeMap Vector Stream)'
              : 'Map Mode: OFFLINE (Direct Local Storage • Zero Network)',
          style: TextStyle(
            color: _isOnlineActive ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentStyle = _vectorStyles[_styleIndex];

    return Stack(
      children: [
        // 1. Core MapLibre Vector Map Engine
        MapLibreMap(
          options: MapOptions(
            style: MapStyle.url(currentStyle['url']!),
            initCamera: CameraUpdate.position(
              center: Geographic(lon: widget.longitude, lat: widget.latitude),
              zoom: 15.0,
            ),
            minZoom: 2.0,
            maxZoom: 20.0,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
          },
          children: [
            // Exact GNSS Position Marker & Accuracy Horizon
            WidgetLayer(
              markers: [
                // GNSS Horizontal Accuracy Radius Indicator
                Marker(
                  point: Geographic(lon: widget.longitude, lat: widget.latitude),
                  size: Size(
                    math.max(28.0, math.min(100.0, widget.accuracy * 2.2)),
                    math.max(28.0, math.min(100.0, widget.accuracy * 2.2)),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF00E5FF).withOpacity(0.12),
                      border: Border.all(
                        color: const Color(0xFF00E5FF).withOpacity(0.4),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                // Physical GPS Location Beacon (Pulsing radar + Heading cone)
                Marker(
                  point: Geographic(lon: widget.longitude, lat: widget.latitude),
                  size: const Size(54, 54),
                  child: _StandingLocationPin(
                    heading: widget.heading,
                    accuracy: widget.accuracy,
                  ),
                ),
              ],
            ),
          ],
        ),

        // 2. Map Floating Tactical Controls (Layer switcher, India Overview, Zoom, Recenter)
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              _MapMiniButton(
                icon: Icons.layers,
                color: const Color(0xFF00E676),
                onPressed: _toggleStyle,
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.public,
                color: const Color(0xFFFF9100),
                onPressed: _viewIndiaOverview,
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.add,
                onPressed: _zoomIn,
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.remove,
                onPressed: _zoomOut,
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

        // 3. Top-Left Status Pill (Location Title, Vector Style & Mode Toggle)
        Positioned(
          left: 12,
          top: 12,
          child: GestureDetector(
            onTap: _toggleOnlineOffline,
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
                        : currentStyle['label']!,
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
                      _isOnlineActive
                          ? 'ONLINE VECTOR'
                          : (_hasCoverageAtLocation ? 'OFFLINE VECTOR PACK' : 'OFFLINE GNSS'),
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
        ),

        // 4. Bottom-Left Latitude / Longitude Pill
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

        // 5. Offline Flight Mode Alert when standing outside downloaded coverage
        if (!_isOnlineActive && !_hasCoverageAtLocation)
          Positioned(
            left: 14,
            right: 14,
            top: 55,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xF20F1722),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x6600E5FF)),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
                ],
              ),
              child: const Row(
                children: [
                  Icon(Icons.cloud_off, color: Color(0xFF00E5FF), size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'OFFLINE FLIGHT MODE • NO DOWNLOADED VECTOR PACK',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Hardware GNSS positioning is 100% active. Download this area while online to view street names, village names, and roads offline.',
                          style: TextStyle(color: Colors.white70, fontSize: 9.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        // 6. Mandatory OpenFreeMap & OpenStreetMap Policy Attribution
        Positioned(
          right: 8,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xCC080D14),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white24, width: 0.8),
            ),
            child: const Text(
              '© OpenFreeMap • © OpenStreetMap contributors',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontWeight: FontWeight.w500,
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
