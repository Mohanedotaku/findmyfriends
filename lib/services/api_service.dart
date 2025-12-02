import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/location_request.dart';
import '../models/location_response.dart';
import '../models/auth_response.dart';

class ApiService {
  static final ApiService instance = ApiService._internal();
  factory ApiService() => instance;
  ApiService._internal();

  static const String baseUrl = 'http://10.0.2.2:5000/api';
  static const Duration timeout = Duration(seconds: 10);

  final _storage = const FlutterSecureStorage();
  String? _cachedToken;

  // ==================== TOKEN MANAGEMENT ====================

  Future<void> saveToken(String token) async {
    _cachedToken = token;
    await _storage.write(key: 'auth_token', value: token);
  }

  Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    _cachedToken = await _storage.read(key: 'auth_token');
    return _cachedToken;
  }

  Future<void> deleteToken() async {
    _cachedToken = null;
    await _storage.delete(key: 'auth_token');
  }

  Future<bool> hasValidToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // Get headers with authentication
  Future<Map<String, String>> _getHeaders() async {
    final headers = {
      'Content-Type': 'application/json',
    };

    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  // ==================== AUTHENTICATION ENDPOINTS ====================

  Future<AuthResponse?> register(
      String username, String email, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username,
              'email': email,
              'password': password,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(jsonDecode(response.body));
        await saveToken(authResponse.token);
        return authResponse;
      } else if (response.statusCode == 400) {
        throw Exception('Username or email already exists');
      } else {
        throw Exception('Registration failed: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      throw Exception('Registration error: $e');
    }
  }

  Future<AuthResponse?> login(String username, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username,
              'password': password,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final authResponse = AuthResponse.fromJson(jsonDecode(response.body));
        await saveToken(authResponse.token);
        return authResponse;
      } else if (response.statusCode == 401) {
        throw Exception('Invalid username or password');
      } else {
        throw Exception('Login failed: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      throw Exception('Login error: $e');
    }
  }

  Future<void> logout() async {
    await deleteToken();
  }

  Future<Map<String, dynamic>?> getCurrentUser() async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(
            Uri.parse('$baseUrl/auth/me'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await deleteToken();
        return null;
      }
    } catch (e) {
      print('Error getting current user: $e');
    }
    return null;
  }

  // ==================== LOCATION REQUESTS ENDPOINTS ====================

  Future<List<LocationRequest>> getAllLocationRequests(
      {int page = 1, int pageSize = 50}) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(
            Uri.parse('$baseUrl/requests?page=$page&pageSize=$pageSize'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => LocationRequest.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else {
        throw Exception('Failed to load requests: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<List<LocationRequest>> getPendingLocationRequests() async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(
            Uri.parse('$baseUrl/requests/pending'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => LocationRequest.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else {
        throw Exception(
            'Failed to load pending requests: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<LocationRequest?> insertLocationRequest(
      LocationRequest request) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/requests'),
            headers: headers,
            body: jsonEncode({
              'phoneNumber': request.phoneNumber,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 201) {
        return LocationRequest.fromJson(jsonDecode(response.body));
      } else if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else {
        throw Exception('Failed to create request: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<void> markRequestAsResponded(int id) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .put(
            Uri.parse('$baseUrl/requests/$id/respond'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else if (response.statusCode != 200) {
        throw Exception(
            'Failed to mark request as responded: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteLocationRequest(int id) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/requests/$id'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else if (response.statusCode != 200) {
        throw Exception('Failed to delete request: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  // ==================== LOCATION RESPONSES ENDPOINTS ====================

  Future<List<LocationResponse>> getAllLocationResponses() async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(
            Uri.parse('$baseUrl/responses'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => LocationResponse.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else {
        throw Exception('Failed to load responses: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<LocationResponse?> insertLocationResponse(
      LocationResponse response) async {
    try {
      final headers = await _getHeaders();
      final httpResponse = await http
          .post(
            Uri.parse('$baseUrl/responses'),
            headers: headers,
            body: jsonEncode({
              'phoneNumber': response.phoneNumber,
              'latitude': response.latitude,
              'longitude': response.longitude,
            }),
          )
          .timeout(timeout);

      if (httpResponse.statusCode == 201) {
        return LocationResponse.fromJson(jsonDecode(httpResponse.body));
      } else if (httpResponse.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else {
        throw Exception(
            'Failed to create response: ${httpResponse.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteLocationResponse(int id) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/responses/$id'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        await deleteToken();
        throw Exception('Unauthorized - Please login again');
      } else if (response.statusCode != 200) {
        throw Exception('Failed to delete response: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('No internet connection');
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      rethrow;
    }
  }

  // ==================== UTILITY ENDPOINTS ====================

  Future<bool> checkHealth() async {
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/health')).timeout(timeout);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
