import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/gnss_location.dart';
import '../models/satellite_info.dart';
import '../services/geocoding_service.dart';
import '../services/location_service.dart';
import '../services/offline_map_service.dart';
import '../utils/coordinate_math.dart';
import '../utils/offline_geocoder.dart';
import '../utils/trilateration_math.dart';
import '../widgets/offline_map_view.dart';
import '../widgets/sky_plot_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocationService _locationService = LocationService.instance;
  final OfflineMapService _mapService = OfflineMapService.instance;
  final GeocodingService _geocodingService = GeocodingService.instance;

  bool _isDownloadingMap = false;
  int _downloadedResources = 0;
  int _totalResources = 0;
  int _downloadedTiles = 0;
  double _downloadedMb = 0.0;
  double _progressPercent = 0.0;
  String _downloadingRegionName = '';
  Map<String, dynamic> _storageStats = {'count': 0, 'sizeMb': 0.0, 'regionsCount': 0};

  GeocodingResult? _currentGeo;
  double? _lastResolvedLat;
  double? _lastResolvedLng;
  bool _isResolvingGeo = false;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    try {
      _refreshStorageStats();
    } catch (_) {}

    try {
      final status = await _locationService.checkGnssHardwareStatus();
      if (!mounted) return;

      if (status['ready'] != true && status['message'] != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFFFF5252),
              content: Text(status['message'] as String),
              duration: const Duration(seconds: 4),
            ),
          );
        });
      }

      await _locationService.startHardwareUpdates();
    } catch (e) {
      debugPrint('Error initializing app: $e');
    }
  }

  Future<void> _refreshStorageStats() async {
    final stats = await _mapService.getStorageStats();
    if (mounted) {
      setState(() => _storageStats = stats);
    }
  }

  void _triggerGeocoding(double lat, double lng) {
    if (_isResolvingGeo) return;
    if (_lastResolvedLat != null && _lastResolvedLng != null) {
      final dLat = (lat - _lastResolvedLat!).abs();
      final dLng = (lng - _lastResolvedLng!).abs();
      if (dLat < 0.0002 && dLng < 0.0002) {
        return; // Position hasn't significantly changed
      }
    }

    _isResolvingGeo = true;
    _lastResolvedLat = lat;
    _lastResolvedLng = lng;

    _geocodingService.resolveLocation(lat, lng).then((res) {
      if (mounted) {
        setState(() {
          _currentGeo = res;
          _isResolvingGeo = false;
        });
      }
    }).catchError((_) {
      if (mounted) {
        setState(() {
          _currentGeo = GeocodingResult.offline(OfflineGeocoder.lookup(lat, lng), lat, lng);
          _isResolvingGeo = false;
        });
      }
    });
  }

  void _copyCoordinates(GnssLocation loc, GeocodingResult geo) {
    final mode = geo.isOnline ? 'ONLINE NETWORK + GNSS' : '100% OFFLINE PURE SATELLITE';
    final text = 'EXACT LOCATION REPORT ($mode):\n'
        'Place: ${geo.full}\n'
        'Lat/Long: ${CoordinateMath.toDD(loc.latitude, loc.longitude)}\n'
        'DMS: ${CoordinateMath.toDMS(loc.latitude, loc.longitude)}\n'
        'UTM: ${CoordinateMath.toUTM(loc.latitude, loc.longitude)}\n'
        'Plus Code: ${CoordinateMath.toPlusCode(loc.latitude, loc.longitude)}\n'
        'Altitude: ${loc.altitude.toStringAsFixed(0)}m MSL\n'
        'Accuracy: ±${loc.accuracy.toStringAsFixed(1)}m\n'
        'Satellites: ${loc.satellitesLocked} locked overhead\n'
        'Provider: ${geo.provider}';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF00E676),
        content: Text(
          'Location & Coordinates copied to clipboard',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Future<void> _showDownloadDialog(GnssLocation loc, GeocodingResult geo) async {
    final double lat = loc.latitude;
    final double lng = loc.longitude;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F1722),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.download_for_offline, color: Color(0xFF00E5FF), size: 22),
                      SizedBox(width: 8),
                      Text(
                        'OFFLINE MAP DOWNLOAD',
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Download maps over network to store on device. Stored maps load automatically in Flight Mode or when signals are lost.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 12),

              // Storage stats pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF080D14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x3300E5FF)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.sd_storage, color: Color(0xFF00E5FF), size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'Saved Vector Packs: ${_storageStats['regionsCount'] ?? 0} (${_storageStats['count'] ?? 0} tiles • ${_storageStats['sizeMb'] ?? 0.0} MB)',
                      style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Option 1: 5 km radius
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF),
                    foregroundColor: const Color(0xFF080D14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startDownload(
                      centerLat: lat,
                      centerLng: lng,
                      radiusKm: 5.0,
                      minZoom: 10,
                      maxZoom: 14,
                      label: '${geo.title} (5 KM)',
                    );
                  },
                  icon: const Icon(Icons.location_city, size: 18),
                  label: const Text('DOWNLOAD LOCAL AREA (5 KM RADIUS • FULL STREETS)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                ),
              ),
              const SizedBox(height: 9),

              // Option 2: 15 km district / city radius
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF00E676),
                    side: const BorderSide(color: Color(0xFF00E676)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startDownload(
                      centerLat: lat,
                      centerLng: lng,
                      radiusKm: 15.0,
                      minZoom: 9,
                      maxZoom: 13,
                      label: '${geo.subtitle} (15 KM)',
                    );
                  },
                  icon: const Icon(Icons.map, size: 18),
                  label: const Text('DOWNLOAD CITY / DISTRICT (15 KM RADIUS)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                ),
              ),
              const SizedBox(height: 9),

              // Option 3: State Region (~60 km)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFFD600),
                    side: const BorderSide(color: Color(0xFFFFD600)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startDownload(
                      centerLat: lat,
                      centerLng: lng,
                      radiusKm: 60.0,
                      minZoom: 7,
                      maxZoom: 11,
                      label: 'State Region (~60 KM)',
                    );
                  },
                  icon: const Icon(Icons.explore, size: 18),
                  label: const Text('DOWNLOAD STATE REGION (~60 KM RADIUS)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                ),
              ),
              const SizedBox(height: 9),

              // Option 4: Whole India Vector Overview Map
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF9100),
                    side: const BorderSide(color: Color(0xFFFF9100)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startIndiaDownload();
                  },
                  icon: const Icon(Icons.public, size: 18),
                  label: const Text('DOWNLOAD WHOLE INDIA MAP (COUNTRY OVERVIEW)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                ),
              ),
              const SizedBox(height: 12),

              if (((_storageStats['regionsCount'] as int?) ?? 0) > 0 || ((_storageStats['count'] as int?) ?? 0) > 0)
                Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      await _mapService.clearAllOfflineRegions();
                      _refreshStorageStats();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 16),
                    label: const Text('Clear All Saved Offline Vector Maps', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _startDownload({
    required double centerLat,
    required double centerLng,
    required double radiusKm,
    required int minZoom,
    required int maxZoom,
    required String label,
  }) {
    setState(() {
      _isDownloadingMap = true;
      _downloadingRegionName = label;
      _downloadedResources = 0;
      _totalResources = 0;
      _downloadedTiles = 0;
      _downloadedMb = 0.0;
      _progressPercent = 0.0;
    });

    _mapService.downloadArea(
      centerLat: centerLat,
      centerLng: centerLng,
      radiusKm: radiusKm,
      minZoom: minZoom,
      maxZoom: maxZoom,
      name: label,
      onProgress: (info) {
        if (mounted) {
          setState(() {
            _downloadedResources = info.completedResources;
            _totalResources = info.totalResources;
            _downloadedTiles = info.completedTiles;
            _downloadedMb = info.sizeMb;
            _progressPercent = info.progressPercent;
          });
        }
      },
    ).then((progress) {
      if (mounted) {
        setState(() => _isDownloadingMap = false);
        _refreshStorageStats();
        final status = progress.status;
        final sizeMb = (status.completedResourceSize / (1024 * 1024)).toStringAsFixed(1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF00E676),
            duration: const Duration(seconds: 4),
            content: Text(
              'Successfully saved vector map for $label!\n${status.completedTileCount} tiles, ${status.completedResourceCount} resources ($sizeMb MB). Works 100% in Flight Mode.',
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
    }).catchError((err) {
      if (mounted) {
        setState(() => _isDownloadingMap = false);
        _refreshStorageStats();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 5),
            content: Text('Download failed: $err'),
          ),
        );
      }
    });
  }

  void _startIndiaDownload() {
    const label = 'Whole India Overview';
    setState(() {
      _isDownloadingMap = true;
      _downloadingRegionName = label;
      _downloadedResources = 0;
      _totalResources = 0;
      _downloadedTiles = 0;
      _downloadedMb = 0.0;
      _progressPercent = 0.0;
    });

    _mapService.downloadBoundingBox(
      minLat: 6.5,
      maxLat: 37.5,
      minLng: 68.0,
      maxLng: 97.5,
      minZoom: 4,
      maxZoom: 7,
      name: label,
      onProgress: (info) {
        if (mounted) {
          setState(() {
            _downloadedResources = info.completedResources;
            _totalResources = info.totalResources;
            _downloadedTiles = info.completedTiles;
            _downloadedMb = info.sizeMb;
            _progressPercent = info.progressPercent;
          });
        }
      },
    ).then((progress) {
      if (mounted) {
        setState(() => _isDownloadingMap = false);
        _refreshStorageStats();
        final status = progress.status;
        final sizeMb = (status.completedResourceSize / (1024 * 1024)).toStringAsFixed(1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF00E676),
            duration: const Duration(seconds: 4),
            content: Text(
              'Successfully saved $label vector map!\n${status.completedTileCount} tiles, ${status.completedResourceCount} resources ($sizeMb MB). Tap the globe icon to view.',
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
    }).catchError((err) {
      if (mounted) {
        setState(() => _isDownloadingMap = false);
        _refreshStorageStats();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 5),
            content: Text('Download failed: $err'),
          ),
        );
      }
    });
  }

  void _showTrilaterationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F1722),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF00E5FF))),
        title: const Row(
          children: [
            Icon(Icons.satellite_alt, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text('GNSS Orbital Physics', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How Location is Found Without Any Cellular/Wi-Fi Signals:',
                style: TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold, fontSize: 13),
              ),
              SizedBox(height: 8),
              Text(
                '1. Orbital Radio Signals: 31 GPS, 24 GLONASS, 30 Galileo, and 30 BeiDou satellites orbit Earth at 20,200 km altitude continuously transmitting atomic-clock time-stamped microwave signals (1575.42 MHz).\n\n'
                '2. Speed-of-Light Time-of-Flight: Your phone’s internal antenna calculates the distance to each satellite by measuring time delay: Distance = c × Δt (where c = 299,792,458 m/s).\n\n'
                '3. 4-Sphere Trilateration: 3 satellites produce overlapping spheres that intersect at 2 points in space (one on Earth, one in outer space). The 4th satellite eliminates the receiver clock bias and resolves your exact latitude, longitude, and altitude.\n\n'
                '4. Offline Geocoding: Once coordinates are solved by physics, the built-in mathematical spatial database maps them to the nearest city, state, country, and landmark with 0 bytes of internet data.',
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('GOT IT', style: TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080D14),
        elevation: 0,
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF00E5FF), width: 1.2),
              ),
              child: const Icon(Icons.gps_fixed, color: Color(0xFF00E5FF), size: 18),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OFFLINE LOCATION FINDER',
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
                Text(
                  'Hardware GNSS • Pure Mathematical Solver',
                  style: TextStyle(color: Color(0xFF00E5FF), fontSize: 9, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF00E5FF), size: 22),
            tooltip: 'Refresh Location',
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF00E5FF),
                  content: Text(
                    'Acquiring fresh live GNSS satellite fix...',
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                  ),
                  duration: Duration(seconds: 2),
                ),
              );
              await _locationService.forceRefreshLocation();
            },
          ),
          StreamBuilder<GnssLocation>(
            stream: _locationService.locationStream,
            initialData: _locationService.lastLocation,
            builder: (context, snapshot) {
              final loc = snapshot.data;
              final isLocked = loc != null && loc.satellitesLocked >= 4;

              return Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isLocked ? const Color(0xFF00E676).withOpacity(0.15) : Colors.amber.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isLocked ? const Color(0xFF00E676) : Colors.amber),
                ),
                child: Row(
                  children: [
                    Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: isLocked ? const Color(0xFF00E676) : Colors.amber)),
                    const SizedBox(width: 5),
                    Text(
                      isLocked ? '${loc.satellitesLocked} SATS' : 'SEARCHING',
                      style: TextStyle(color: isLocked ? const Color(0xFF00E676) : Colors.amber, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<GnssLocation>(
        stream: _locationService.locationStream,
        initialData: _locationService.lastLocation,
        builder: (context, locSnapshot) {
          final loc = locSnapshot.data;

          return StreamBuilder<List<SatelliteInfo>>(
            stream: _locationService.satellitesStream,
            initialData: _locationService.currentSatellites,
            builder: (context, satsSnapshot) {
              final satellites = satsSnapshot.data ?? [];

              if (loc == null) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFF00E5FF)),
                      const SizedBox(height: 18),
                      const Text('Acquiring Direct GNSS Satellites...', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      const Text('100% Offline • Works Everywhere on Earth', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                );
              }

              // Safely trigger hybrid geocoding after the current frame to prevent setState during build
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _triggerGeocoding(loc.latitude, loc.longitude);
              });
              final geo = _currentGeo ?? GeocodingResult.offline(OfflineGeocoder.lookup(loc.latitude, loc.longitude), loc.latitude, loc.longitude);
              final sunPos = CoordinateMath.calculateSolarPosition(loc.latitude, loc.longitude, DateTime.now().toUtc());

              return Column(
                children: [
                  // 1. TOP 46%: THE MAP (PINPOINTING EXACTLY WHERE WE STAND)
                  Expanded(
                    flex: 46,
                    child: OfflineMapView(
                      latitude: loc.latitude,
                      longitude: loc.longitude,
                      heading: loc.heading,
                      accuracy: loc.accuracy,
                      locationTitle: geo.title,
                      isOnline: geo.isOnline,
                    ),
                  ),

                  // Download Progress Banner if downloading
                  if (_isDownloadingMap)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      color: const Color(0xFF131B26),
                      child: Row(
                        children: [
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00E5FF))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Downloading Vector Map: $_downloadingRegionName (${_progressPercent.toStringAsFixed(1)}%)',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '$_downloadedResources / $_totalResources resources • $_downloadedTiles tiles (${_downloadedMb.toStringAsFixed(1)} MB)',
                                  style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 9.5),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              _mapService.cancelActiveDownload();
                              setState(() => _isDownloadingMap = false);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF5252).withOpacity(0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFFF5252)),
                              ),
                              child: const Text('CANCEL', style: TextStyle(color: Color(0xFFFF5252), fontSize: 9.5, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // 2. BOTTOM 54%: TACTICAL LOCATION & MATHEMATICS DASHBOARD
                  Expanded(
                    flex: 54,
                    child: Container(
                      color: const Color(0xFF080D14),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                        children: [
                          // A. EXACT LOCATION HERO CARD WITH HUMAN-READABLE PLACE NAME
                          _buildLocationHeroCard(loc, geo),

                          const SizedBox(height: 12),

                          // B. PRIMARY ACTION BUTTONS
                          Row(
                            children: [
                              Expanded(
                                flex: 35,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF00E5FF),
                                    foregroundColor: const Color(0xFF080D14),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () async {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: Color(0xFF00E5FF),
                                        content: Text('Acquiring fresh live location...', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                    await _locationService.forceRefreshLocation();
                                  },
                                  icon: const Icon(Icons.my_location, size: 17),
                                  label: const Text('REFRESH', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 32,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF00E676),
                                    side: const BorderSide(color: Color(0xFF00E676), width: 1.2),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => _copyCoordinates(loc, geo),
                                  icon: const Icon(Icons.copy, size: 16),
                                  label: const Text('COPY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 33,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white70,
                                    side: const BorderSide(color: Colors.white24, width: 1.2),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: () => _showDownloadDialog(loc, geo),
                                  icon: const Icon(Icons.download, size: 16),
                                  label: const Text('OFFLINE MAP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10)),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // C. MATHEMATICAL PROJECTIONS & CODES (UTM, DMS, Plus Code, Sun)
                          _buildMathProjectionsCard(loc, sunPos),

                          const SizedBox(height: 12),

                          // D. SATELLITE CONSTELLATION RADAR & TRILATERATION
                          _buildSatelliteRadarCard(loc, satellites),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildLocationHeroCard(GnssLocation loc, GeocodingResult geo) {
    final isOnline = geo.isOnline;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1722),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOnline
              ? const Color(0xFF00E676).withOpacity(0.5)
              : const Color(0xFF00E5FF).withOpacity(0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Connection Mode Banner
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isOnline
                      ? const Color(0xFF00E676).withOpacity(0.18)
                      : const Color(0xFF00E5FF).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isOnline ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isOnline ? 'ONLINE • NETWORK + GNSS' : '100% OFFLINE • SATELLITE GNSS',
                      style: TextStyle(
                        color: isOnline ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '±${loc.accuracy.toStringAsFixed(1)}m precision',
                  style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2. Human-Readable Location Name
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: (isOnline ? const Color(0xFF00E676) : const Color(0xFF00E5FF)).withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on,
                  color: isOnline ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      geo.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      geo.subtitle,
                      style: TextStyle(
                        color: isOnline ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${geo.proximity} • ${geo.provider}',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Digital Plus Code Address Pill
          if (geo.plusCode.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF080D14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x4D00E5FF)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tag, color: Color(0xFF00E5FF), size: 14),
                  const SizedBox(width: 6),
                  const Text('DIGITAL ADDRESS: ', style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: SelectableText(
                      geo.plusCode,
                      style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 10),

          // 3. High-Precision Coordinates
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: SelectableText(
                  CoordinateMath.toDD(loc.latitude, loc.longitude),
                  style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 18, fontWeight: FontWeight.w900, fontFamily: 'monospace'),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(4)),
                child: const Text('WGS-84', style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 4. Mini metrics: Altitude, Heading, Speed
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMiniItem('ALTITUDE', '${loc.altitude.toStringAsFixed(0)} m MSL', const Color(0xFFFFAB00), Icons.terrain),
              _buildMiniItem('BEARING', '${loc.heading.toStringAsFixed(0)}° (${TrilaterationMath.bearingToCardinal(loc.heading)})', Colors.white, Icons.explore),
              _buildMiniItem('SPEED', '${(loc.speed * 3.6).toStringAsFixed(1)} km/h', const Color(0xFF76FF03), Icons.speed),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMathProjectionsCard(GnssLocation loc, Map<String, double> sunPos) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.functions, color: Color(0xFF00E5FF), size: 16),
              SizedBox(width: 6),
              Text('MATHEMATICAL GEODETIC PROJECTIONS', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          _buildRow('UTM Grid (Paper/Military Map)', CoordinateMath.toUTM(loc.latitude, loc.longitude)),
          const SizedBox(height: 8),
          _buildRow('Degrees Minutes Seconds (DMS)', CoordinateMath.toDMS(loc.latitude, loc.longitude)),
          const SizedBox(height: 8),
          _buildRow('Plus Code (Offline Base-20 Spatial Code)', CoordinateMath.toPlusCode(loc.latitude, loc.longitude)),
          const SizedBox(height: 8),
          _buildRow('Solar Bearing (Speed-of-Light Ephemeris)', 'Azimuth ${sunPos['azimuth']!.toStringAsFixed(0)}° (${TrilaterationMath.bearingToCardinal(sunPos['azimuth']!)}) • Elev ${sunPos['elevation']!.toStringAsFixed(0)}°'),
        ],
      ),
    );
  }

  Widget _buildSatelliteRadarCard(GnssLocation loc, List<SatelliteInfo> sats) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.radar, color: Color(0xFF00E5FF), size: 16),
                  SizedBox(width: 6),
                  Text('SATELLITE SKY PLOT & TRILATERATION', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
              GestureDetector(
                onTap: _showTrilaterationDialog,
                child: const Text('HOW IT WORKS', style: TextStyle(color: Color(0xFF00E5FF), fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: SkyPlotWidget(satellites: sats, userHeading: loc.heading, size: 210),
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 12,
            alignment: WrapAlignment.center,
            children: [
              _DotLegend(color: Color(0xFF00E5FF), label: 'GPS'),
              _DotLegend(color: Color(0xFFFF5252), label: 'GLONASS'),
              _DotLegend(color: Color(0xFF00E676), label: 'Galileo'),
              _DotLegend(color: Color(0xFFFFD600), label: 'BeiDou'),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFF080D14), borderRadius: BorderRadius.circular(8)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statText('IN VIEW', '${sats.length}'),
                _statText('LOCKED', '${loc.satellitesLocked}'),
                _statText('HDOP', '${loc.hdop}'),
                _statText('ORBIT', '20,200 km'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniItem(String label, String value, Color color, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 11, color: Colors.white38),
            const SizedBox(width: 3),
            Text(label, style: const TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
      ],
    );
  }

  Widget _buildRow(String title, String val) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0xFF080D14), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          SelectableText(val, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Widget _statText(String l, String v) {
    return Column(
      children: [
        Text(l, style: const TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold)),
        Text(v, style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
      ],
    );
  }
}

class _DotLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _DotLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}
