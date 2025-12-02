import 'package:flutter/services.dart';
import 'api_service.dart';
import 'location_service.dart';
import 'notification_service.dart';
import '../models/location_request.dart';
import '../models/location_response.dart';

class SmsService {
  static final SmsService instance = SmsService._init();
  SmsService._init();

  static const String locationRequestMessage = "please send me your location";
  static const MethodChannel _channel = MethodChannel('direct_sms');

  // Initialize SMS service
  Future<void> initialize() async {
    // Platform channel is ready to use
    print('SMS Service initialized with native platform channel');

    // Request receive SMS permission
    try {
      await _channel.invokeMethod('requestReceiveSmsPermission');
      print('RECEIVE_SMS permission granted');
    } catch (e) {
      print('RECEIVE_SMS permission error: $e');
    }

    // Set up SMS receiver listener
    _channel.setMethodCallHandler(_handleIncomingSms);
  }

  // Handle incoming SMS messages
  Future<void> _handleIncomingSms(MethodCall call) async {
    if (call.method == 'onSmsReceived') {
      final String sender = call.arguments['sender'];
      final String body = call.arguments['body'];

      print('SMS received from $sender: $body');

      // Check if it's a location request
      if (body.toLowerCase().contains('please send me your location')) {
        await _handleLocationRequest(sender);
      }
      // Check if it's a location response
      else if (body.contains('LAT:') && body.contains('LON:')) {
        await _handleLocationResponse(sender, body);
      }
    }
  }

  // Handle incoming location request
  Future<void> _handleLocationRequest(String sender) async {
    try {
      // Save to API
      final request = LocationRequest(
        phoneNumber: sender,
        timestamp: DateTime.now(),
        isResponded: false,
      );
      final createdRequest =
          await ApiService.instance.insertLocationRequest(request);

      // Show notification
      await NotificationService.instance.showLocationRequestNotification(
        phoneNumber: sender,
        requestId: createdRequest?.id ?? 0,
      );

      print('Location request saved from $sender');
    } catch (e) {
      print('Error handling location request: $e');
    }
  }

  // Handle incoming location response
  Future<void> _handleLocationResponse(String sender, String body) async {
    try {
      // Parse location
      final response = LocationResponse.fromSmsMessage(body, sender);

      if (response == null) {
        print('Could not parse location from SMS');
        return;
      }

      // Save to API
      await ApiService.instance.insertLocationResponse(response);

      // Show notification
      await NotificationService.instance.showLocationResponseNotification(
        phoneNumber: sender,
        latitude: response.latitude,
        longitude: response.longitude,
      );

      print('Location response saved from $sender');
    } catch (e) {
      print('Error handling location response: $e');
    }
  } // Send location request SMS directly using native code

  Future<bool> sendLocationRequest(String phoneNumber) async {
    try {
      // Clean phone number (remove spaces, dashes, parentheses)
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[\s\-\(\)]'), '');

      final bool result = await _channel.invokeMethod('send', {
        'phone': cleanNumber,
        'message': locationRequestMessage,
      });

      if (result) {
        print('Location request SMS sent successfully to $phoneNumber');
      }
      return result;
    } catch (e) {
      print('Error sending SMS: $e');
      return false;
    }
  }

  // Send location response SMS directly using native code
  Future<bool> sendLocationResponse(
      String phoneNumber, String locationString) async {
    try {
      // Clean phone number (remove spaces, dashes, parentheses)
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[\s\-\(\)]'), '');

      final bool result = await _channel.invokeMethod('send', {
        'phone': cleanNumber,
        'message': locationString,
      });

      if (result) {
        print('Location response SMS sent successfully to $phoneNumber');
      }
      return result;
    } catch (e) {
      print('Error sending location response: $e');
      return false;
    }
  }

  // Respond to location request (get location and send SMS automatically)
  Future<bool> respondToLocationRequest(
      String phoneNumber, int requestId) async {
    try {
      // Get current location
      final locationString =
          await LocationService.instance.getCurrentLocationString();

      if (locationString == null) {
        print('Failed to get current location');
        return false;
      }

      // Send SMS automatically via native code
      final success = await sendLocationResponse(phoneNumber, locationString);

      if (success) {
        // Mark request as responded via API
        await ApiService.instance.markRequestAsResponded(requestId);
        return true;
      }

      return false;
    } catch (e) {
      print('Error responding to location request: $e');
      return false;
    }
  }
}
