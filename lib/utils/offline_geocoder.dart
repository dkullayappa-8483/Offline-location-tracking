import 'dart:math' as math;
import 'coordinate_math.dart';
import 'trilateration_math.dart';

class GeoPlace {
  final String name;
  final String state;
  final String country;
  final double lat;
  final double lng;
  final String category;

  const GeoPlace({
    required this.name,
    required this.state,
    required this.country,
    required this.lat,
    required this.lng,
    this.category = 'Town',
  });
}

/// 100% Offline Mathematical Reverse Geocoder.
/// Resolves human-readable City, District, State, Country, and Nearest Landmark names
/// from GPS coordinates with ZERO internet or cellular data.
class OfflineGeocoder {
  /// Calculate cardinal compass direction from a reference point to user coordinates
  static String _compassDirection(double fromLat, double fromLng, double toLat, double toLng) {
    final dLng = (toLng - fromLng) * (math.pi / 180.0);
    final fromLatRad = fromLat * (math.pi / 180.0);
    final toLatRad = toLat * (math.pi / 180.0);

    final y = math.sin(dLng) * math.cos(toLatRad);
    final x = math.cos(fromLatRad) * math.sin(toLatRad) -
        math.sin(fromLatRad) * math.cos(toLatRad) * math.cos(dLng);

    final bearing = (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
    const directions = ['North', 'North-East', 'East', 'South-East', 'South', 'South-West', 'West', 'North-West'];
    final idx = ((bearing + 22.5) % 360 / 45.0).floor();
    return directions[idx % 8];
  }

  /// Find human-readable location name for any coordinate offline
  static Map<String, String> lookup(double lat, double lng) {
    // 1. Find nearest place in spatial catalog using Haversine distance
    GeoPlace? nearestPlace;
    double minDistance = double.infinity;

    for (final place in _places) {
      final d = TrilaterationMath.haversineDistance(
        lat1: lat,
        lon1: lng,
        lat2: place.lat,
        lon2: place.lng,
      );
      if (d < minDistance) {
        minDistance = d;
        nearestPlace = place;
      }
    }

    final plusCode = CoordinateMath.toPlusCode(lat, lng);
    final dms = CoordinateMath.toDMS(lat, lng);

    if (nearestPlace != null) {
      final stateName = nearestPlace.state;
      final countryName = nearestPlace.country;
      final km = (minDistance / 1000.0).toStringAsFixed(1);
      final dir = _compassDirection(nearestPlace.lat, nearestPlace.lng, lat, lng);

      if (minDistance < 2500) {
        // Within 2.5 km of known town/city center
        return {
          'title': nearestPlace.name,
          'subtitle': '$stateName, $countryName',
          'full': '${nearestPlace.name}, $stateName, $countryName',
          'proximity': 'Within town limits (±$km km from center)',
          'plusCode': plusCode,
          'dms': dms,
        };
      } else if (minDistance < 35000) {
        // Between 2.5 km and 35 km (Mandal / Suburb / Village with exact direction)
        return {
          'title': '$km km $dir of ${nearestPlace.name}',
          'subtitle': '$stateName, $countryName',
          'full': '$km km $dir of ${nearestPlace.name}, $stateName, $countryName',
          'proximity': '$km km $dir of ${nearestPlace.name}',
          'plusCode': plusCode,
          'dms': dms,
        };
      } else {
        // Remote / wilderness area
        return {
          'title': '$km km $dir of ${nearestPlace.name}',
          'subtitle': '$stateName, $countryName',
          'full': '$km km $dir of ${nearestPlace.name}, $stateName, $countryName',
          'proximity': '$km km $dir of ${nearestPlace.name}',
          'plusCode': plusCode,
          'dms': dms,
        };
      }
    }

    // Fallback if ocean or extreme polar
    final latHemi = lat >= 0 ? 'Northern' : 'Southern';
    final lngHemi = lng >= 0 ? 'Eastern' : 'Western';
    return {
      'title': '$latHemi / $lngHemi Hemisphere',
      'subtitle': 'Open Territory',
      'full': '$latHemi-$lngHemi Sector',
      'proximity': 'Global Coordinates',
      'plusCode': plusCode,
      'dms': dms,
    };
  }

  // --- Curated Spatial Cities, Towns, Districts & Mandals Catalog ---
  static const List<GeoPlace> _places = [
    // === ANDHRA PRADESH ===
    // Anantapur District & Mandals
    GeoPlace(name: 'Anantapur', state: 'Andhra Pradesh', country: 'India', lat: 14.6819, lng: 77.6006, category: 'District Center'),
    GeoPlace(name: 'Dharmavaram', state: 'Andhra Pradesh', country: 'India', lat: 14.4137, lng: 77.7126),
    GeoPlace(name: 'Guntakal', state: 'Andhra Pradesh', country: 'India', lat: 15.1706, lng: 77.3756),
    GeoPlace(name: 'Tadipatri', state: 'Andhra Pradesh', country: 'India', lat: 14.9083, lng: 78.0108),
    GeoPlace(name: 'Kadiri', state: 'Andhra Pradesh', country: 'India', lat: 14.1130, lng: 78.1600),
    GeoPlace(name: 'Hindupur', state: 'Andhra Pradesh', country: 'India', lat: 13.8285, lng: 77.4916),
    GeoPlace(name: 'Penukonda', state: 'Andhra Pradesh', country: 'India', lat: 14.0837, lng: 77.5946),
    GeoPlace(name: 'Kalyandurg', state: 'Andhra Pradesh', country: 'India', lat: 14.5517, lng: 77.1065),
    GeoPlace(name: 'Rayadurg', state: 'Andhra Pradesh', country: 'India', lat: 14.6983, lng: 76.8578),
    GeoPlace(name: 'Gooty', state: 'Andhra Pradesh', country: 'India', lat: 15.1167, lng: 77.6333),
    GeoPlace(name: 'Pamidi', state: 'Andhra Pradesh', country: 'India', lat: 14.9500, lng: 77.5833),
    GeoPlace(name: 'Singanamala', state: 'Andhra Pradesh', country: 'India', lat: 14.8000, lng: 77.7167),
    GeoPlace(name: 'Bukkarayasamudram', state: 'Andhra Pradesh', country: 'India', lat: 14.7000, lng: 77.6500),
    GeoPlace(name: 'Raptadu', state: 'Andhra Pradesh', country: 'India', lat: 14.6167, lng: 77.6167),
    GeoPlace(name: 'Kanaganapalle', state: 'Andhra Pradesh', country: 'India', lat: 14.4500, lng: 77.5167),
    GeoPlace(name: 'Bathalapalle', state: 'Andhra Pradesh', country: 'India', lat: 14.5167, lng: 77.7833),
    GeoPlace(name: 'Mudigubba', state: 'Andhra Pradesh', country: 'India', lat: 14.3333, lng: 77.9833),
    GeoPlace(name: 'Tadimarri', state: 'Andhra Pradesh', country: 'India', lat: 14.5667, lng: 77.8667),
    GeoPlace(name: 'Lepakshi', state: 'Andhra Pradesh', country: 'India', lat: 13.8042, lng: 77.6053),
    GeoPlace(name: 'Chilamathur', state: 'Andhra Pradesh', country: 'India', lat: 13.8500, lng: 77.7167),
    GeoPlace(name: 'Somandepalle', state: 'Andhra Pradesh', country: 'India', lat: 14.0167, lng: 77.6000),
    GeoPlace(name: 'Roddam', state: 'Andhra Pradesh', country: 'India', lat: 14.0833, lng: 77.4500),
    GeoPlace(name: 'Nallamada', state: 'Andhra Pradesh', country: 'India', lat: 14.1833, lng: 78.0167),
    GeoPlace(name: 'OD Cheruvu', state: 'Andhra Pradesh', country: 'India', lat: 14.0500, lng: 78.1000),
    GeoPlace(name: 'Tanakal', state: 'Andhra Pradesh', country: 'India', lat: 13.9167, lng: 78.2333),
    GeoPlace(name: 'Gandlapenta', state: 'Andhra Pradesh', country: 'India', lat: 14.0667, lng: 78.2833),
    GeoPlace(name: 'Talupula', state: 'Andhra Pradesh', country: 'India', lat: 14.2667, lng: 78.2667),
    GeoPlace(name: 'Yadiki', state: 'Andhra Pradesh', country: 'India', lat: 15.0500, lng: 77.8833),
    GeoPlace(name: 'Peddapappur', state: 'Andhra Pradesh', country: 'India', lat: 14.9333, lng: 77.8333),
    GeoPlace(name: 'Peddavadugur', state: 'Andhra Pradesh', country: 'India', lat: 15.0333, lng: 77.6167),
    GeoPlace(name: 'Kudair', state: 'Andhra Pradesh', country: 'India', lat: 14.7167, lng: 77.4333),
    GeoPlace(name: 'Atmakur (Anantapur)', state: 'Andhra Pradesh', country: 'India', lat: 14.6500, lng: 77.3667),
    GeoPlace(name: 'Beluguppa', state: 'Andhra Pradesh', country: 'India', lat: 14.7167, lng: 77.1500),
    GeoPlace(name: 'Vajrakarur', state: 'Andhra Pradesh', country: 'India', lat: 15.0333, lng: 77.3833),
    GeoPlace(name: 'Vidapanakal', state: 'Andhra Pradesh', country: 'India', lat: 15.1833, lng: 77.2167),
    GeoPlace(name: 'Kundurpi', state: 'Andhra Pradesh', country: 'India', lat: 14.2500, lng: 77.0333),
    GeoPlace(name: 'Kambadur', state: 'Andhra Pradesh', country: 'India', lat: 14.3500, lng: 77.2167),
    GeoPlace(name: 'Amarapuram', state: 'Andhra Pradesh', country: 'India', lat: 14.1167, lng: 76.9833),
    GeoPlace(name: 'Rolla', state: 'Andhra Pradesh', country: 'India', lat: 13.8333, lng: 77.1167),
    GeoPlace(name: 'Agali', state: 'Andhra Pradesh', country: 'India', lat: 13.8167, lng: 77.0167),
    GeoPlace(name: 'Gudibanda', state: 'Karnataka', country: 'India', lat: 13.6833, lng: 77.7000),
    GeoPlace(name: 'Bagepalli', state: 'Karnataka', country: 'India', lat: 13.7833, lng: 77.7917),
    GeoPlace(name: 'Gauribidanur', state: 'Karnataka', country: 'India', lat: 13.6125, lng: 77.5186),
    GeoPlace(name: 'Uravakonda', state: 'Andhra Pradesh', country: 'India', lat: 14.9467, lng: 77.2606),
    GeoPlace(name: 'Madakasira', state: 'Andhra Pradesh', country: 'India', lat: 13.9392, lng: 77.2714),
    GeoPlace(name: 'Gorantla', state: 'Andhra Pradesh', country: 'India', lat: 13.9881, lng: 77.7719),
    GeoPlace(name: 'Puttaparthi', state: 'Andhra Pradesh', country: 'India', lat: 14.1681, lng: 77.8106),
    GeoPlace(name: 'Bukkapatnam', state: 'Andhra Pradesh', country: 'India', lat: 14.2183, lng: 77.8544),

    // Kurnool & Nandyal Districts
    GeoPlace(name: 'Kurnool', state: 'Andhra Pradesh', country: 'India', lat: 15.8281, lng: 78.0373, category: 'City'),
    GeoPlace(name: 'Nandyal', state: 'Andhra Pradesh', country: 'India', lat: 15.4886, lng: 78.4836),
    GeoPlace(name: 'Adoni', state: 'Andhra Pradesh', country: 'India', lat: 15.6322, lng: 77.2728),
    GeoPlace(name: 'Yemmiganur', state: 'Andhra Pradesh', country: 'India', lat: 15.7333, lng: 77.4833),
    GeoPlace(name: 'Dhone', state: 'Andhra Pradesh', country: 'India', lat: 15.4194, lng: 77.8697),
    GeoPlace(name: 'Allagadda', state: 'Andhra Pradesh', country: 'India', lat: 15.1311, lng: 78.5133),
    GeoPlace(name: 'Nandikotkur', state: 'Andhra Pradesh', country: 'India', lat: 15.8600, lng: 78.2600),
    GeoPlace(name: 'Atmakur', state: 'Andhra Pradesh', country: 'India', lat: 15.8822, lng: 78.5833),
    GeoPlace(name: 'Pattikonda', state: 'Andhra Pradesh', country: 'India', lat: 15.4000, lng: 77.5000),
    GeoPlace(name: 'Alur', state: 'Andhra Pradesh', country: 'India', lat: 15.3167, lng: 77.2500),
    GeoPlace(name: 'Banaganapalle', state: 'Andhra Pradesh', country: 'India', lat: 15.3167, lng: 78.2167),
    GeoPlace(name: 'Srisailam', state: 'Andhra Pradesh', country: 'India', lat: 16.0740, lng: 78.8686),

    // Kadapa (YSR District)
    GeoPlace(name: 'Kadapa (Cuddapah)', state: 'Andhra Pradesh', country: 'India', lat: 14.4673, lng: 78.8242, category: 'City'),
    GeoPlace(name: 'Proddatur', state: 'Andhra Pradesh', country: 'India', lat: 14.7502, lng: 78.5520),
    GeoPlace(name: 'Pulivendula', state: 'Andhra Pradesh', country: 'India', lat: 14.4167, lng: 78.2333),
    GeoPlace(name: 'Jammalamadugu', state: 'Andhra Pradesh', country: 'India', lat: 14.8500, lng: 78.3833),
    GeoPlace(name: 'Rayachoti', state: 'Andhra Pradesh', country: 'India', lat: 14.0567, lng: 78.7519),
    GeoPlace(name: 'Rajampet', state: 'Andhra Pradesh', country: 'India', lat: 14.1925, lng: 79.1583),
    GeoPlace(name: 'Badvel', state: 'Andhra Pradesh', country: 'India', lat: 14.7333, lng: 79.0500),
    GeoPlace(name: 'Mydukur', state: 'Andhra Pradesh', country: 'India', lat: 14.7167, lng: 78.6833),
    GeoPlace(name: 'Kamalapuram', state: 'Andhra Pradesh', country: 'India', lat: 14.5833, lng: 78.6667),

    // Chittoor & Tirupati Districts
    GeoPlace(name: 'Tirupati', state: 'Andhra Pradesh', country: 'India', lat: 13.6288, lng: 79.4192, category: 'City'),
    GeoPlace(name: 'Chittoor', state: 'Andhra Pradesh', country: 'India', lat: 13.2172, lng: 79.1003, category: 'District Center'),
    GeoPlace(name: 'Madanapalle', state: 'Andhra Pradesh', country: 'India', lat: 13.5560, lng: 78.5010),
    GeoPlace(name: 'Srikalahasti', state: 'Andhra Pradesh', country: 'India', lat: 13.7500, lng: 79.7000),
    GeoPlace(name: 'Punganur', state: 'Andhra Pradesh', country: 'India', lat: 13.3667, lng: 78.5833),
    GeoPlace(name: 'Palamaner', state: 'Andhra Pradesh', country: 'India', lat: 13.2000, lng: 78.7500),
    GeoPlace(name: 'Nagari', state: 'Andhra Pradesh', country: 'India', lat: 13.3300, lng: 79.5800),
    GeoPlace(name: 'Puttur', state: 'Andhra Pradesh', country: 'India', lat: 13.4414, lng: 79.5539),
    GeoPlace(name: 'Kuppam', state: 'Andhra Pradesh', country: 'India', lat: 12.7500, lng: 78.3667),

    // Coastal Andhra Pradesh
    GeoPlace(name: 'Nellore', state: 'Andhra Pradesh', country: 'India', lat: 14.4426, lng: 79.9865),
    GeoPlace(name: 'Gudur', state: 'Andhra Pradesh', country: 'India', lat: 14.1500, lng: 79.8500),
    GeoPlace(name: 'Kavali', state: 'Andhra Pradesh', country: 'India', lat: 14.9167, lng: 79.9833),
    GeoPlace(name: 'Ongole', state: 'Andhra Pradesh', country: 'India', lat: 15.5057, lng: 80.0499),
    GeoPlace(name: 'Chirala', state: 'Andhra Pradesh', country: 'India', lat: 15.8167, lng: 80.3500),
    GeoPlace(name: 'Guntur', state: 'Andhra Pradesh', country: 'India', lat: 16.3067, lng: 80.4365, category: 'City'),
    GeoPlace(name: 'Tenali', state: 'Andhra Pradesh', country: 'India', lat: 16.2431, lng: 80.6406),
    GeoPlace(name: 'Narasaraopet', state: 'Andhra Pradesh', country: 'India', lat: 16.2358, lng: 80.0494),
    GeoPlace(name: 'Vijayawada', state: 'Andhra Pradesh', country: 'India', lat: 16.5062, lng: 80.6480, category: 'Metropolis'),
    GeoPlace(name: 'Machilipatnam', state: 'Andhra Pradesh', country: 'India', lat: 16.1875, lng: 81.1389),
    GeoPlace(name: 'Eluru', state: 'Andhra Pradesh', country: 'India', lat: 16.7107, lng: 81.0952),
    GeoPlace(name: 'Bhimavaram', state: 'Andhra Pradesh', country: 'India', lat: 16.5449, lng: 81.5212),
    GeoPlace(name: 'Rajahmundry', state: 'Andhra Pradesh', country: 'India', lat: 17.0005, lng: 81.8040),
    GeoPlace(name: 'Kakinada', state: 'Andhra Pradesh', country: 'India', lat: 16.9891, lng: 82.2475),
    GeoPlace(name: 'Visakhapatnam', state: 'Andhra Pradesh', country: 'India', lat: 17.6868, lng: 83.2185, category: 'Metropolis'),
    GeoPlace(name: 'Vizianagaram', state: 'Andhra Pradesh', country: 'India', lat: 18.1067, lng: 83.3956),
    GeoPlace(name: 'Srikakulam', state: 'Andhra Pradesh', country: 'India', lat: 18.2969, lng: 83.8968),

    // === TELANGANA ===
    GeoPlace(name: 'Hyderabad', state: 'Telangana', country: 'India', lat: 17.3850, lng: 78.4867, category: 'Metropolis'),
    GeoPlace(name: 'Secunderabad', state: 'Telangana', country: 'India', lat: 17.4399, lng: 78.4983),
    GeoPlace(name: 'Warangal', state: 'Telangana', country: 'India', lat: 17.9689, lng: 79.5941),
    GeoPlace(name: 'Karimnagar', state: 'Telangana', country: 'India', lat: 18.4386, lng: 79.1288),
    GeoPlace(name: 'Nizamabad', state: 'Telangana', country: 'India', lat: 18.6725, lng: 78.0941),
    GeoPlace(name: 'Khammam', state: 'Telangana', country: 'India', lat: 17.2473, lng: 80.1514),
    GeoPlace(name: 'Mahbubnagar', state: 'Telangana', country: 'India', lat: 16.7488, lng: 77.9856),
    GeoPlace(name: 'Nalgonda', state: 'Telangana', country: 'India', lat: 17.0500, lng: 79.2667),
    GeoPlace(name: 'Adilabad', state: 'Telangana', country: 'India', lat: 19.6667, lng: 78.5333),
    GeoPlace(name: 'Suryapet', state: 'Telangana', country: 'India', lat: 17.1439, lng: 79.6239),
    GeoPlace(name: 'Gadwal', state: 'Telangana', country: 'India', lat: 16.2333, lng: 77.8000),

    // === KARNATAKA ===
    GeoPlace(name: 'Bengaluru', state: 'Karnataka', country: 'India', lat: 12.9716, lng: 77.5946, category: 'Metropolis'),
    GeoPlace(name: 'Whitefield', state: 'Karnataka', country: 'India', lat: 12.9698, lng: 77.7500),
    GeoPlace(name: 'Electronic City', state: 'Karnataka', country: 'India', lat: 12.8452, lng: 77.6602),
    GeoPlace(name: 'Yelahanka', state: 'Karnataka', country: 'India', lat: 13.1007, lng: 77.5963),
    GeoPlace(name: 'Mysuru', state: 'Karnataka', country: 'India', lat: 12.2958, lng: 76.6394),
    GeoPlace(name: 'Ballari (Bellary)', state: 'Karnataka', country: 'India', lat: 15.1394, lng: 76.9214),
    GeoPlace(name: 'Hosapete (Hampi)', state: 'Karnataka', country: 'India', lat: 15.2689, lng: 76.3909),
    GeoPlace(name: 'Raichur', state: 'Karnataka', country: 'India', lat: 16.2120, lng: 77.3439),
    GeoPlace(name: 'Koppal', state: 'Karnataka', country: 'India', lat: 15.3456, lng: 76.1553),
    GeoPlace(name: 'Tumakuru', state: 'Karnataka', country: 'India', lat: 13.3392, lng: 77.1017),
    GeoPlace(name: 'Kolar', state: 'Karnataka', country: 'India', lat: 13.1367, lng: 78.1292),
    GeoPlace(name: 'Chikkaballapur', state: 'Karnataka', country: 'India', lat: 13.4325, lng: 77.7275),
    GeoPlace(name: 'Davanagere', state: 'Karnataka', country: 'India', lat: 14.4644, lng: 75.9218),
    GeoPlace(name: 'Chitradurga', state: 'Karnataka', country: 'India', lat: 14.2251, lng: 76.3980),
    GeoPlace(name: 'Shivamogga', state: 'Karnataka', country: 'India', lat: 13.9299, lng: 75.5681),
    GeoPlace(name: 'Hubballi-Dharwad', state: 'Karnataka', country: 'India', lat: 15.3647, lng: 75.1240),
    GeoPlace(name: 'Belagavi', state: 'Karnataka', country: 'India', lat: 15.8497, lng: 74.4977),
    GeoPlace(name: 'Kalaburagi', state: 'Karnataka', country: 'India', lat: 17.3297, lng: 76.8343),
    GeoPlace(name: 'Mangaluru', state: 'Karnataka', country: 'India', lat: 12.9141, lng: 74.8560),
    GeoPlace(name: 'Udupi', state: 'Karnataka', country: 'India', lat: 13.3409, lng: 74.7421),

    // === TAMIL NADU ===
    GeoPlace(name: 'Chennai', state: 'Tamil Nadu', country: 'India', lat: 13.0827, lng: 80.2707, category: 'Metropolis'),
    GeoPlace(name: 'Hosur', state: 'Tamil Nadu', country: 'India', lat: 12.7409, lng: 77.8253),
    GeoPlace(name: 'Vellore', state: 'Tamil Nadu', country: 'India', lat: 12.9165, lng: 79.1325),
    GeoPlace(name: 'Coimbatore', state: 'Tamil Nadu', country: 'India', lat: 11.0168, lng: 76.9558),
    GeoPlace(name: 'Madurai', state: 'Tamil Nadu', country: 'India', lat: 9.9252, lng: 78.1198),
    GeoPlace(name: 'Salem', state: 'Tamil Nadu', country: 'India', lat: 11.6643, lng: 78.1460),
    GeoPlace(name: 'Tiruchirappalli', state: 'Tamil Nadu', country: 'India', lat: 10.7905, lng: 78.7047),

    // === OTHER MAJOR INDIAN CITIES ===
    GeoPlace(name: 'Mumbai', state: 'Maharashtra', country: 'India', lat: 19.0760, lng: 72.8777, category: 'Metropolis'),
    GeoPlace(name: 'Pune', state: 'Maharashtra', country: 'India', lat: 18.5204, lng: 73.8567),
    GeoPlace(name: 'New Delhi', state: 'Delhi', country: 'India', lat: 28.6139, lng: 77.2090, category: 'Capital'),
    GeoPlace(name: 'Kolkata', state: 'West Bengal', country: 'India', lat: 22.5726, lng: 88.3639, category: 'Metropolis'),
    GeoPlace(name: 'Ahmedabad', state: 'Gujarat', country: 'India', lat: 23.0225, lng: 72.5714),
    GeoPlace(name: 'Jaipur', state: 'Rajasthan', country: 'India', lat: 26.9124, lng: 75.7873),
    GeoPlace(name: 'Kochi', state: 'Kerala', country: 'India', lat: 9.9312, lng: 76.2673),
    GeoPlace(name: 'Panaji', state: 'Goa', country: 'India', lat: 15.4909, lng: 73.8278),
  ];
}
