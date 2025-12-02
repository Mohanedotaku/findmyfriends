# FindMyFriends Flutter - Migration from SQLite to MySQL API

## Overview

This guide will help you migrate the Flutter FindMyFriends app from using local SQLite database to a centralized MySQL database accessed via the .NET 8 REST API.

## Prerequisites

- ✅ .NET 8 API running at http://localhost:5000 (see BACKEND_INSTRUCTIONS.md)
- ✅ WAMP Server running with MySQL database
- ✅ Flutter SDK installed
- ✅ Android emulator or device for testing

## Migration Steps

### Step 1: Update Dependencies

#### Remove SQLite packages:

```bash
cd C:\Ing-3\Mobile\T\findmyfriends
flutter pub remove sqflite path
```

#### Add HTTP package:

```bash
flutter pub add http
```

#### Update pubspec.yaml to include:

```yaml
dependencies:
  flutter:
    sdk: flutter

  # HTTP client for API calls
  http: ^1.1.0

  # Location services (keep existing)
  geolocator: ^10.1.0

  # Runtime permissions (keep existing)
  permission_handler: ^11.0.1

  # Local notifications (keep existing)
  flutter_local_notifications: ^17.2.3

  # Open external apps (keep existing)
  url_launcher: ^6.2.2

  # Date/time formatting (keep existing)
  intl: ^0.18.1
```

### Step 2: Configure Network Security (Android)

#### Create network_security_config.xml

Create file: `android/app/src/main/res/xml/network_security_config.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="true">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="true">10.0.2.2</domain>
        <domain includeSubdomains="true">localhost</domain>
    </domain-config>
</network-security-config>
```

#### Update AndroidManifest.xml

In `android/app/src/main/AndroidManifest.xml`, add to `<application>` tag:

```xml
<application
    android:label="findmyfriends"
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher"
    android:usesCleartextTraffic="true"
    android:networkSecurityConfig="@xml/network_security_config">
```

### Step 3: Add Internet Permission

In `android/app/src/main/AndroidManifest.xml`, add before `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
```

### Step 4: Create API Service

Create new file: `lib/services/api_service.dart`

```dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/location_request.dart';
import '../models/location_response.dart';

class ApiService {
  static final ApiService instance = ApiService._init();
  ApiService._init();

  // API Base URL
  // Use 10.0.2.2 for Android emulator (maps to localhost on host machine)
  // Use your computer's IP address for real devices (e.g., 192.168.1.100)
  static const String baseUrl = 'http://10.0.2.2:5000/api';

  // Timeout duration
  static const Duration timeout = Duration(seconds: 10);

  // Helper method to get headers
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  // ==================== LOCATION REQUESTS ====================

  /// Get all location requests
  Future<List<LocationRequest>> getAllLocationRequests() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/requests'), headers: _headers)
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => LocationRequest.fromJson(json)).toList();
      } else {
        throw HttpException('Failed to load requests: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Get pending location requests only
  Future<List<LocationRequest>> getPendingLocationRequests() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/requests/pending'), headers: _headers)
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => LocationRequest.fromJson(json)).toList();
      } else {
        throw HttpException('Failed to load pending requests: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Create new location request
  Future<LocationRequest> insertLocationRequest(LocationRequest request) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/requests'),
            headers: _headers,
            body: json.encode({
              'phoneNumber': request.phoneNumber,
              'message': 'please send me your location',
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        return LocationRequest.fromJson(data);
      } else {
        throw HttpException('Failed to create request: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Mark request as responded
  Future<void> markRequestAsResponded(int id) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/requests/$id/respond'),
            headers: _headers,
          )
          .timeout(timeout);

      if (response.statusCode != 204) {
        throw HttpException('Failed to mark as responded: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Delete location request
  Future<void> deleteLocationRequest(int id) async {
    try {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/requests/$id'),
            headers: _headers,
          )
          .timeout(timeout);

      if (response.statusCode != 204) {
        throw HttpException('Failed to delete request: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  // ==================== LOCATION RESPONSES ====================

  /// Get all location responses
  Future<List<LocationResponse>> getAllLocationResponses() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/responses'), headers: _headers)
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => LocationResponse.fromJson(json)).toList();
      } else {
        throw HttpException('Failed to load responses: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Create new location response
  Future<LocationResponse> insertLocationResponse(LocationResponse response) async {
    try {
      final httpResponse = await http
          .post(
            Uri.parse('$baseUrl/responses'),
            headers: _headers,
            body: json.encode({
              'phoneNumber': response.phoneNumber,
              'latitude': response.latitude,
              'longitude': response.longitude,
            }),
          )
          .timeout(timeout);

      if (httpResponse.statusCode == 201) {
        final data = json.decode(httpResponse.body);
        return LocationResponse.fromJson(data);
      } else {
        throw HttpException('Failed to create response: ${httpResponse.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  /// Delete location response
  Future<void> deleteLocationResponse(int id) async {
    try {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/responses/$id'),
            headers: _headers,
          )
          .timeout(timeout);

      if (response.statusCode != 204) {
        throw HttpException('Failed to delete response: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection. Check your network.');
    } on TimeoutException {
      throw Exception('Request timeout. Server may be down.');
    }
  }

  // ==================== UTILITY ====================

  /// Check API health
  Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'), headers: _headers)
          .timeout(timeout);

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
```

### Step 5: Update Model Classes

#### Update lib/models/location_request.dart

Add JSON serialization methods:

```dart
class LocationRequest {
  int? id;
  String phoneNumber;
  String? message;
  DateTime timestamp;
  bool isResponded;

  LocationRequest({
    this.id,
    required this.phoneNumber,
    this.message,
    required this.timestamp,
    this.isResponded = false,
  });

  // Convert from JSON (API response)
  factory LocationRequest.fromJson(Map<String, dynamic> json) {
    return LocationRequest(
      id: json['id'],
      phoneNumber: json['phoneNumber'] ?? json['phone_number'] ?? '',
      message: json['message'],
      timestamp: DateTime.parse(json['timestamp']),
      isResponded: json['isResponded'] ?? json['is_responded'] ?? false,
    );
  }

  // Convert to JSON (for API requests)
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'phoneNumber': phoneNumber,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'isResponded': isResponded,
    };
  }

  // Keep old toMap for backward compatibility (if needed)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'isResponded': isResponded ? 1 : 0,
    };
  }

  // Keep old fromMap for backward compatibility (if needed)
  factory LocationRequest.fromMap(Map<String, dynamic> map) {
    return LocationRequest(
      id: map['id'],
      phoneNumber: map['phoneNumber'] ?? '',
      message: map['message'],
      timestamp: DateTime.parse(map['timestamp']),
      isResponded: map['isResponded'] == 1 || map['isResponded'] == true,
    );
  }
}
```

#### Update lib/models/location_response.dart

Add JSON serialization methods:

```dart
class LocationResponse {
  int? id;
  String phoneNumber;
  double latitude;
  double longitude;
  DateTime timestamp;

  LocationResponse({
    this.id,
    required this.phoneNumber,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
  });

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

  // Keep old toMap for backward compatibility (if needed)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Keep old fromMap for backward compatibility (if needed)
  factory LocationResponse.fromMap(Map<String, dynamic> map) {
    return LocationResponse(
      id: map['id'],
      phoneNumber: map['phoneNumber'] ?? '',
      latitude: map['latitude'],
      longitude: map['longitude'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}
```

### Step 6: Delete SQLite Database Service

**Delete the file**: `lib/services/database_service.dart`

This is no longer needed as we're using the API now.

### Step 7: Update SMS Service

Replace all `DatabaseService.instance` calls with `ApiService.instance` calls in `lib/services/sms_service.dart`:

```dart
// OLD:
await DatabaseService.instance.insertLocationRequest(request);

// NEW:
await ApiService.instance.insertLocationRequest(request);

// OLD:
await DatabaseService.instance.insertLocationResponse(response);

// NEW:
await ApiService.instance.insertLocationResponse(response);
```

### Step 8: Update All Screens

#### Update lib/screens/history_screen.dart

Replace database calls:

```dart
import '../services/api_service.dart'; // Add this import

// Replace this:
// final responses = await DatabaseService.instance.getAllLocationResponses();

// With this:
final responses = await ApiService.instance.getAllLocationResponses();

// Replace delete calls:
// await DatabaseService.instance.deleteLocationResponse(response.id!);

// With:
await ApiService.instance.deleteLocationResponse(response.id!);
```

#### Update lib/screens/notifications_screen.dart

Replace database calls:

```dart
import '../services/api_service.dart'; // Add this import

// Replace this:
// final requests = await DatabaseService.instance.getPendingLocationRequests();

// With this:
final requests = await ApiService.instance.getPendingLocationRequests();

// Replace delete calls:
// await DatabaseService.instance.deleteLocationRequest(request.id!);

// With:
await ApiService.instance.deleteLocationRequest(request.id!);
```

### Step 9: Update Notification Service

In `lib/services/notification_service.dart`, update badge count to use API:

```dart
import 'api_service.dart'; // Add this import

// Update badge count from API
Future<void> updateBadgeCount() async {
  try {
    final pendingRequests = await ApiService.instance.getPendingLocationRequests();
    _badgeCount = pendingRequests.length;
    if (_onBadgeCountChanged != null) {
      _onBadgeCountChanged!(_badgeCount);
    }
  } catch (e) {
    print('Error updating badge count: $e');
    // Keep current count on error
  }
}
```

### Step 10: Add Error Handling UI

Create a helper widget for showing connection errors:

```dart
// Add to lib/widgets/error_widget.dart
import 'package:flutter/material.dart';

class ConnectionErrorWidget extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ConnectionErrorWidget({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              'Connection Error',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
```

### Step 11: Testing

#### Test Checklist:

1. **Start WAMP Server** (ensure green icon)
2. **Start .NET API**: `cd fiendmyfriends && dotnet run`
3. **Verify API**: Open http://localhost:5000/swagger
4. **Run Flutter app**: `flutter run`

#### Test Scenarios:

- [ ] Send SMS request → Should save to MySQL via API
- [ ] View history → Should load from MySQL via API
- [ ] Tap notification → Should auto-respond and save via API
- [ ] Delete history item → Should delete from MySQL via API
- [ ] Badge counter → Should reflect pending requests from MySQL
- [ ] Test with airplane mode → Should show error message
- [ ] Test with API down → Should show connection error

### Step 12: Configure for Real Device

If testing on a real Android device (not emulator):

1. Find your computer's IP address:

   ```bash
   # Windows
   ipconfig
   # Look for IPv4 Address (e.g., 192.168.1.100)
   ```

2. Update `lib/services/api_service.dart`:

   ```dart
   static const String baseUrl = 'http://192.168.1.100:5000/api';
   ```

3. Ensure your phone and computer are on the same WiFi network

4. Configure Windows Firewall to allow port 5000

## Troubleshooting

### "SocketException: Failed host lookup"

- **Emulator**: Use `10.0.2.2` instead of `localhost`
- **Real Device**: Use your computer's IP address
- Verify WAMP and API are running

### "TimeoutException"

- Check WAMP Server is running (green icon)
- Check .NET API is running (`dotnet run`)
- Verify firewall allows port 5000

### "Connection refused"

- API might not be running
- Check port 5000 is not blocked
- Try accessing http://localhost:5000/swagger in browser

### JSON parsing errors

- Verify API response format matches model classes
- Check API is returning correct data types
- Use Swagger UI to test API responses

### CORS errors (shouldn't happen with current setup)

- Verify CORS is configured in Program.cs
- Check `app.UseCors("AllowFlutterApp")` is called

## Summary of Changes

**Files to Create:**

- ✅ `lib/services/api_service.dart` - HTTP client for API calls
- ✅ `android/app/src/main/res/xml/network_security_config.xml` - Allow cleartext HTTP

**Files to Update:**

- ✅ `pubspec.yaml` - Add http package, remove sqflite
- ✅ `android/app/src/main/AndroidManifest.xml` - Add network permissions
- ✅ `lib/models/location_request.dart` - Add JSON methods
- ✅ `lib/models/location_response.dart` - Add JSON methods
- ✅ `lib/services/sms_service.dart` - Use ApiService instead of DatabaseService
- ✅ `lib/services/notification_service.dart` - Use ApiService for badge count
- ✅ `lib/screens/history_screen.dart` - Use ApiService
- ✅ `lib/screens/notifications_screen.dart` - Use ApiService

**Files to Delete:**

- ❌ `lib/services/database_service.dart` - No longer needed

## Next Steps After Migration

1. **Add Authentication** - Implement JWT tokens for API security
2. **Add Caching** - Cache API responses for offline viewing
3. **Add Sync Indicator** - Show when syncing with server
4. **Optimize Network Calls** - Batch operations, reduce API calls
5. **Deploy API to Cloud** - Azure, AWS, or other hosting
6. **Update API URL** - Change to production URL in api_service.dart
