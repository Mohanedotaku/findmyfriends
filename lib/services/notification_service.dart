import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:typed_data';
import 'dart:ui';
import 'api_service.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  NotificationService._init();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  // Badge counter for notification icon
  int _badgeCount = 0;

  // Callback for notification tap
  Function(String?)? _onNotificationTapCallback;

  // Callback for badge count changes
  Function(int)? _onBadgeCountChanged;

  // Get current badge count
  int get badgeCount => _badgeCount;

  // Set badge count change handler
  void setBadgeCountChangeHandler(Function(int) handler) {
    _onBadgeCountChanged = handler;
  }

  // Update badge count from API
  Future<void> updateBadgeCount() async {
    try {
      final pendingRequests =
          await ApiService.instance.getPendingLocationRequests();
      _badgeCount = pendingRequests.length;
      if (_onBadgeCountChanged != null) {
        _onBadgeCountChanged!(_badgeCount);
      }
    } catch (e) {
      print('Error updating badge count: $e');
      // Keep current count on error
    }
  }

  // Reset badge count
  void resetBadgeCount() {
    _badgeCount = 0;
    if (_onBadgeCountChanged != null) {
      _onBadgeCountChanged!(_badgeCount);
    }
  }

  // Set notification tap handler
  void setNotificationTapHandler(Function(String?) handler) {
    _onNotificationTapCallback = handler;
  }

  // Initialize notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    _isInitialized = true;
  }

  // Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    print('Notification tapped: ${response.payload}');
    // Call the callback if it's set
    if (_onNotificationTapCallback != null) {
      _onNotificationTapCallback!(response.payload);
    }
  }

  // Request notification permission (Android 13+)
  Future<bool> requestNotificationPermission() async {
    if (await Permission.notification.isGranted) {
      return true;
    }

    final status = await Permission.notification.request();
    return status.isGranted;
  }

  // Show notification for incoming location request
  Future<void> showLocationRequestNotification({
    required String phoneNumber,
    required int requestId,
  }) async {
    await initialize();
    await requestNotificationPermission();

    // Update badge count from database
    await updateBadgeCount();

    // Strong vibration pattern: [delay, vibrate, pause, vibrate, pause, vibrate]
    final vibrationPattern =
        Int64List.fromList([0, 1000, 500, 1000, 500, 1000]);

    final androidDetails = AndroidNotificationDetails(
      'location_requests',
      'Location Requests',
      channelDescription: 'Notifications for incoming location requests',
      importance: Importance.max, // Maximum importance for heads-up
      priority: Priority.max,
      showWhen: true,
      autoCancel: true, // Allow dismissal
      enableVibration: true,
      vibrationPattern: vibrationPattern,
      playSound: true,
      enableLights: true,
      ledColor: const Color(0xFFFF0000), // Red LED
      ledOnMs: 1000,
      ledOffMs: 500,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      ticker: '📍 New location request from $phoneNumber',
      number: _badgeCount, // Show badge number on notification
      styleInformation: BigTextStyleInformation(
        '$phoneNumber is requesting your location. Tap this notification to open the app and respond.',
        htmlFormatBigText: true,
        contentTitle: '📍 LOCATION REQUEST #$_badgeCount',
        htmlFormatContentTitle: true,
        summaryText: 'Tap to respond',
        htmlFormatSummaryText: true,
      ),
      category: AndroidNotificationCategory.message,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    await _notifications.show(
      requestId,
      '📍 LOCATION REQUEST #$_badgeCount',
      '$phoneNumber wants your location. Tap to respond.',
      notificationDetails,
      payload: 'location_request:$phoneNumber:$requestId',
    );
  }

  // Show notification for received location response
  Future<void> showLocationResponseNotification({
    required String phoneNumber,
    required double latitude,
    required double longitude,
  }) async {
    await initialize();
    await requestNotificationPermission();

    // Strong vibration pattern: [delay, vibrate, pause, vibrate]
    final vibrationPattern = Int64List.fromList([0, 800, 400, 800]);

    final androidDetails = AndroidNotificationDetails(
      'location_responses',
      'Location Responses',
      channelDescription: 'Notifications for received location responses',
      importance: Importance.max, // Maximum importance for heads-up
      priority: Priority.max,
      showWhen: true,
      autoCancel: true, // Allow dismissal
      enableVibration: true,
      vibrationPattern: vibrationPattern,
      playSound: true,
      enableLights: true,
      ledColor: const Color(0xFF00FF00), // Green LED
      ledOnMs: 1000,
      ledOffMs: 500,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      ticker: '🗺️ Location received from $phoneNumber',
      styleInformation: BigTextStyleInformation(
        'Received location from $phoneNumber:\nLatitude: $latitude\nLongitude: $longitude\n\nTap to view on map.',
        htmlFormatBigText: true,
        contentTitle: '🗺️ LOCATION RECEIVED',
        htmlFormatContentTitle: true,
        summaryText: 'Tap to view',
        htmlFormatSummaryText: true,
      ),
      category: AndroidNotificationCategory.message,
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      '🗺️ LOCATION RECEIVED',
      'Got location from $phoneNumber. Tap to view.',
      notificationDetails,
      payload: 'location_response:$phoneNumber:$latitude:$longitude',
    );
  }

  // Cancel all notifications
  Future<void> cancelAll() async {
    await _notifications.cancelAll();
    await updateBadgeCount(); // Update badge from database
  }

  // Cancel specific notification
  Future<void> cancel(int id) async {
    await _notifications.cancel(id);
    await updateBadgeCount(); // Update badge from database
  }
}
