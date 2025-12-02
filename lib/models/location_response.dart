class LocationResponse {
  final int? id;
  final String phoneNumber;
  final double latitude;
  final double longitude;
  final DateTime timestamp;

  LocationResponse({
    this.id,
    required this.phoneNumber,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
  });

  // Convert to Map for SQLite (keep for backward compatibility)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Create from Map (SQLite) (keep for backward compatibility)
  factory LocationResponse.fromMap(Map<String, dynamic> map) {
    return LocationResponse(
      id: map['id'],
      phoneNumber: map['phoneNumber'],
      latitude: map['latitude'],
      longitude: map['longitude'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }

  // Convert from JSON (API response)
  factory LocationResponse.fromJson(Map<String, dynamic> json) {
    return LocationResponse(
      id: json['id'],
      phoneNumber: json['phoneNumber'] ?? json['phone_number'] ?? '',
      latitude: (json['latitude'] is String)
          ? double.parse(json['latitude'])
          : (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] is String)
          ? double.parse(json['longitude'])
          : (json['longitude'] as num).toDouble(),
      timestamp: DateTime.parse(json['timestamp']),
    );
  }

  // Convert to JSON (for API requests)
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'phoneNumber': phoneNumber,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Parse from SMS message
  // Expected format: "LAT:12.345678,LON:98.765432"
  static LocationResponse? fromSmsMessage(String message, String phoneNumber) {
    try {
      final latMatch = RegExp(r'LAT:([-\d.]+)').firstMatch(message);
      final lonMatch = RegExp(r'LON:([-\d.]+)').firstMatch(message);

      if (latMatch != null && lonMatch != null) {
        return LocationResponse(
          phoneNumber: phoneNumber,
          latitude: double.parse(latMatch.group(1)!),
          longitude: double.parse(lonMatch.group(1)!),
          timestamp: DateTime.now(),
        );
      }
    } catch (e) {
      print('Error parsing location from SMS: $e');
    }
    return null;
  }

  // Format for SMS sending
  String toSmsMessage() {
    return 'LAT:$latitude,LON:$longitude';
  }
}
