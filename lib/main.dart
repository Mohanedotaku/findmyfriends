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
    // Set up notification tap handler
    NotificationService.instance
        .setNotificationTapHandler(_handleNotificationTap);

    // Set up badge count change handler
    NotificationService.instance
        .setBadgeCountChangeHandler(_handleBadgeCountChange);

    // Initialize badge count from database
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

    // Parse the payload
    if (payload.startsWith('location_request:')) {
      // Extract phone number and request ID from payload
      // Format: "location_request:phoneNumber:requestId"
      final parts = payload.split(':');
      if (parts.length >= 3) {
        final phoneNumber = parts[1];
        final requestId = int.tryParse(parts[2]);

        if (requestId != null) {
          // Automatically respond to the request
          print(
              'Auto-responding to request from $phoneNumber (ID: $requestId)');

          try {
            final success = await SmsService.instance.respondToLocationRequest(
              phoneNumber,
              requestId,
            );

            if (success) {
              print('Location sent automatically to $phoneNumber');
              // Update badge count after responding
              await NotificationService.instance.updateBadgeCount();
            } else {
              print('Failed to send location automatically');
            }
          } catch (e) {
            print('Error auto-responding: $e');
          }
        }
      }

      // Navigate to Requests tab (index 2)
      setState(() {
        _selectedIndex = 2;
      });
    } else if (payload.startsWith('location_response:')) {
      // Navigate to History tab (index 1)
      setState(() {
        _selectedIndex = 1;
      });
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });

    // Update badge count when navigating to Requests tab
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
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/login', (route) => false);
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
