class LocationRequest {
  final int? id;
  final String phoneNumber;
  final DateTime timestamp;
  final bool isResponded;

  LocationRequest({
    this.id,
    required this.phoneNumber,
    required this.timestamp,
    this.isResponded = false,
  });

  // Convert to Map for SQLite (keep for backward compatibility)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'timestamp': timestamp.toIso8601String(),
      'isResponded': isResponded ? 1 : 0,
    };
  }

  // Create from Map (SQLite) (keep for backward compatibility)
  factory LocationRequest.fromMap(Map<String, dynamic> map) {
    return LocationRequest(
      id: map['id'],
      phoneNumber: map['phoneNumber'],
      timestamp: DateTime.parse(map['timestamp']),
      isResponded: map['isResponded'] == 1,
    );
  }

  // Convert from JSON (API response)
  factory LocationRequest.fromJson(Map<String, dynamic> json) {
    return LocationRequest(
      id: json['id'],
      phoneNumber: json['phoneNumber'] ?? json['phone_number'] ?? '',
      timestamp: DateTime.parse(json['timestamp']),
      isResponded: json['isResponded'] ?? json['is_responded'] ?? false,
    );
  }

  // Convert to JSON (for API requests)
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'phoneNumber': phoneNumber,
      'timestamp': timestamp.toIso8601String(),
      'isResponded': isResponded,
    };
  }
}
