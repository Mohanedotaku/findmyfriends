import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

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
