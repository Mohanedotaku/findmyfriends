# Flutter Authentication Implementation Guide

## Overview

This guide adds JWT-based authentication to the FindMyFriends Flutter app, including login/register screens, secure token storage, and automatic token inclusion in all API requests.

## Architecture Changes

### Authentication Flow

1. **App Launch** → Check for stored token → If valid: Navigate to home → If invalid: Show login
2. **Register** → Get token → Store securely → Navigate to home
3. **Login** → Get token → Store securely → Navigate to home
4. **API Calls** → Automatically include token in Authorization header
5. **Logout** → Delete token → Navigate to login

### New Screens

- Login Screen
- Register Screen
- Splash Screen (checks authentication status)

### Updated Services

- ApiService: Add token management and automatic header injection
- AuthService: Handle login, register, logout, token storage

## Step 1: Add Required Packages

**File: `pubspec.yaml`** - Add these dependencies:

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  telephony: ^0.2.0
  geolocator: ^13.0.2
  permission_handler: ^11.3.1
  flutter_local_notifications: ^18.0.1
  url_launcher: ^6.3.1
  intl: ^0.19.0
  http: ^1.5.0

  # NEW: Authentication packages
  flutter_secure_storage: ^9.2.2 # Secure token storage
  shared_preferences: ^2.3.3 # Store user preferences
  jwt_decoder: ^2.0.1 # Decode JWT tokens

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0
```

Run:

```powershell
flutter pub get
```

## Step 2: Create Authentication Models

**File: `lib/models/user.dart` (NEW)**

```dart
class User {
  final int id;
  final String username;
  final String email;

  User({
    required this.id,
    required this.username,
    required this.email,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['userId'] ?? json['id'],
      username: json['username'],
      email: json['email'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
    };
  }
}
```

**File: `lib/models/auth_response.dart` (NEW)**

```dart
import 'user.dart';

class AuthResponse {
  final User user;
  final String token;
  final DateTime expiresAt;

  AuthResponse({
    required this.user,
    required this.token,
    required this.expiresAt,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      user: User.fromJson(json),
      token: json['token'],
      expiresAt: DateTime.parse(json['expiresAt']),
    );
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}
```

## Step 3: Update ApiService with Authentication

**File: `lib/services/api_service.dart` (MAJOR UPDATE)**

Replace the entire file with this version that includes token management:

```dart
import 'dart:convert';
import 'dart:io';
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
        final authResponse =
            AuthResponse.fromJson(jsonDecode(response.body));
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
        final authResponse =
            AuthResponse.fromJson(jsonDecode(response.body));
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
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(timeout);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
```

## Step 4: Create Authentication Screens

**File: `lib/screens/login_screen.dart` (NEW)**

```dart
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final authResponse = await ApiService.instance.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (authResponse != null && mounted) {
        // Navigate to home and remove all previous routes
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo or App Icon
                  Icon(
                    Icons.location_on,
                    size: 80,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),

                  // App Title
                  Text(
                    'FindMyFriends',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Share your location with friends',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                  ),
                  const SizedBox(height: 48),

                  // Username Field
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your username';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Login Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Login',
                            style: TextStyle(fontSize: 16),
                          ),
                  ),
                  const SizedBox(height: 16),

                  // Register Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      TextButton(
                        onPressed: _isLoading
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const RegisterScreen(),
                                  ),
                                );
                              },
                        child: const Text('Register'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

**File: `lib/screens/register_screen.dart` (NEW)**

```dart
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final authResponse = await ApiService.instance.register(
        _usernameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (authResponse != null && mounted) {
        // Navigate to home and remove all previous routes
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Icon
                  Icon(
                    Icons.person_add,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 32),

                  // Username Field
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a username';
                      }
                      if (value.length < 3) {
                        return 'Username must be at least 3 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email),
                      border: OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!value.contains('@')) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a password';
                      }
                      if (value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Confirm Password Field
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(
                              () => _obscureConfirmPassword = !_obscureConfirmPassword);
                        },
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    enabled: !_isLoading,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your password';
                      }
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Register Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Register',
                            style: TextStyle(fontSize: 16),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

**File: `lib/screens/splash_screen.dart` (NEW)**

```dart
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'login_screen.dart';
import '../main.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthentication();
  }

  Future<void> _checkAuthentication() async {
    // Wait a moment for splash screen effect
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // Check if user has valid token
    final hasToken = await ApiService.instance.hasValidToken();

    if (hasToken) {
      // Try to get current user to verify token is still valid
      final user = await ApiService.instance.getCurrentUser();

      if (user != null && mounted) {
        // Token is valid, navigate to home
        Navigator.of(context).pushReplacementNamed('/home');
        return;
      }
    }

    // No valid token, navigate to login
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.location_on,
              size: 100,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              'FindMyFriends',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
```

## Step 5: Add Logout to Main Screen

**File: `lib/main.dart` (UPDATE)**

Add logout button to the app bar and update routing:

```dart
import 'package:flutter/material.dart';
import 'screens/compose_screen.dart';
import 'screens/history_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'services/sms_service.dart';
import 'services/notification_service.dart';
import 'services/api_service.dart';

// Global navigator key for navigation from anywhere
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize services
  await NotificationService.instance.initialize();
  await SmsService.instance.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'FindMyFriends',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/home': (context) => const MyHomePage(),
      },
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 0;
  int _notificationBadgeCount = 0;

  static const List<Widget> _screens = [
    ComposeScreen(),
    HistoryScreen(),
    NotificationsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    NotificationService.instance
        .setNotificationTapHandler(_handleNotificationTap);
    NotificationService.instance
        .setBadgeCountChangeHandler(_handleBadgeCountChange);
    _updateBadgeFromDatabase();
  }

  Future<void> _updateBadgeFromDatabase() async {
    await NotificationService.instance.updateBadgeCount();
  }

  void _handleBadgeCountChange(int count) {
    setState(() {
      _notificationBadgeCount = count;
    });
  }

  void _handleNotificationTap(String? payload) async {
    if (payload == null) return;

    if (payload.startsWith('location_request:')) {
      final parts = payload.split(':');
      if (parts.length >= 3) {
        final phoneNumber = parts[1];
        final requestId = int.tryParse(parts[2]);

        if (requestId != null) {
          print(
              'Auto-responding to request from $phoneNumber (ID: $requestId)');

          try {
            final success = await SmsService.instance.respondToLocationRequest(
              phoneNumber,
              requestId,
            );

            if (success) {
              print('Location sent automatically to $phoneNumber');
              await NotificationService.instance.updateBadgeCount();
            } else {
              print('Failed to send location automatically');
            }
          } catch (e) {
            print('Error auto-responding: $e');
          }
        }
      }

      setState(() {
        _selectedIndex = 2;
      });
    } else if (payload.startsWith('location_response:')) {
      setState(() {
        _selectedIndex = 1;
      });
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });

    if (index == 2) {
      NotificationService.instance.updateBadgeCount();
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService.instance.logout();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  Widget _buildNotificationIcon() {
    if (_notificationBadgeCount == 0) {
      return const Icon(Icons.notifications);
    }

    return Stack(
      children: [
        const Icon(Icons.notifications),
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(10),
            ),
            constraints: const BoxConstraints(
              minWidth: 16,
              minHeight: 16,
            ),
            child: Text(
              '$_notificationBadgeCount',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FindMyFriends'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Colors.deepPurple,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.edit),
            label: 'Compose',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: _buildNotificationIcon(),
            label: 'Requests',
          ),
        ],
      ),
    );
  }
}
```

## Step 6: Handle 401 Unauthorized Errors Globally

Add a global error handler that automatically logs out users when their token expires.

**File: `lib/services/api_service.dart`** - Already handles 401 errors by calling `deleteToken()` in each method

The current implementation automatically clears the token on 401 errors. To redirect to login, you can add a callback or use a navigation service.

## Step 7: Testing the Authentication Flow

### Start Backend API

```powershell
cd "path\to\fiendmyfriends"
dotnet run
```

### Run Flutter App

```powershell
flutter run
```

### Test Scenarios

1. **First Launch**

   - Should show splash screen → Login screen
   - No token stored yet

2. **Register New User**

   - Click "Register" on login screen
   - Fill form: username, email, password
   - Should navigate to home screen
   - Token saved in secure storage

3. **Logout and Login**

   - Click logout button in app bar
   - Confirm logout dialog
   - Should navigate to login screen
   - Login with same credentials
   - Should navigate back to home

4. **Token Persistence**

   - Login successfully
   - Close app completely
   - Reopen app
   - Should automatically navigate to home (token still valid)

5. **Token Expiration**

   - After 7 days (or manually delete token from backend)
   - App should detect invalid token
   - Navigate to login screen

6. **API Call with Token**
   - Send location request
   - Check network tab - should include "Authorization: Bearer ..." header
   - Data should be saved to your user account only

## Security Best Practices

### Production Checklist

1. **HTTPS Only**

   - Use https:// URLs in production
   - Update `api_service.dart` baseUrl
   - Configure SSL certificate on backend

2. **Secure Storage**

   - `flutter_secure_storage` uses:
     - iOS: Keychain
     - Android: EncryptedSharedPreferences (AES encryption)

3. **Token Refresh** (Optional Enhancement)

   - Implement refresh tokens for longer sessions
   - Add `/api/auth/refresh` endpoint
   - Automatically refresh before expiration

4. **Biometric Authentication** (Optional)

   - Add `local_auth` package
   - Require fingerprint/face ID for app access
   - Keep token secure even if device is stolen

5. **Network Security**
   - Remove cleartext traffic in production
   - Update `network_security_config.xml`

## Troubleshooting

### "No internet connection" error

- Check WAMP Server is running
- Check .NET API is running (`dotnet run`)
- Verify emulator can reach 10.0.2.2:5000

### "Unauthorized - Please login again"

- Token expired (>7 days old)
- Backend JWT settings changed
- User deleted from database

### Token not persisting

- Check `flutter_secure_storage` permissions
- On iOS: Ensure keychain access is configured
- On Android: Check encryption is supported (API 23+)

### Registration fails with "already exists"

- Username or email already in database
- Check MySQL: `SELECT * FROM users;`
- Use different credentials

## Next Steps

1. **Profile Screen** - View/edit user info
2. **Password Reset** - Email verification flow
3. **Phone Number Verification** - SMS OTP
4. **Social Login** - Google, Facebook, etc.
5. **Friend System** - Add friends by username instead of phone number

## Complete Flow Diagram

```
App Launch
    ↓
Splash Screen
    ↓
[Check Token] ──→ Valid Token ──→ Home Screen
    ↓                                    ↓
No/Invalid Token                    [Use App]
    ↓                                    ↓
Login Screen ←────────────────── Logout Button
    ↓
[Login/Register]
    ↓
Get JWT Token
    ↓
Store in Secure Storage
    ↓
Home Screen
```

Your app now has complete authentication with secure token management!
