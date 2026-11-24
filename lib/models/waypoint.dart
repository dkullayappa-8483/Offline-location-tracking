/// A saved offline point of interest or marker for returning back.
class Waypoint {
  final String id;
  final String title;
  final double latitude;
  final double longitude;
  final double altitude;
  final DateTime createdAt;

  const Waypoint({
    required this.id,
    required this.title,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'latitude': latitude,
    'longitude': longitude,
    'altitude': altitude,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Waypoint.fromJson(Map<String, dynamic> json) => Waypoint(
    id: json['id'] as String,
    title: json['title'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    altitude: (json['altitude'] as num).toDouble(),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
