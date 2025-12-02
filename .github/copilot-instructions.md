# FindMyFriends - AI Coding Agent Instructions

## Project Overview

FindMyFriends is a Flutter mobile application that enables location sharing via SMS. Users can request a friend's location by sending an SMS, which triggers an in-app notification prompting the recipient to share their location. The response is sent back via SMS and stored in a history view with Google Maps integration.

### Core Features

1. **Send Location Request**: Compose phone number and send "please send me your location" SMS
2. **Receive & Respond**: Receive SMS → Get in-app notification → Click notification → Grant location permission → Auto-respond with location via SMS
3. **Location History**: View all received location responses with phone number, timestamp, and coordinates → Tap to open in Google Maps

### User Flow

- **Sender**: Enter phone number → Send SMS request → Wait for response → View location in history → Open Google Maps
- **Receiver**: Get SMS → Receive in-app notification → Tap notification → App opens → Grant location permission → Auto-send location via SMS

### App Structure (3 Main Interfaces)

1. **Compose Screen**: Phone number input + Send button (SMS composition)
2. **History Screen**: List of location responses (phone number, timestamp, coordinates) with Google Maps integration
3. **Notifications Screen**: Incoming location requests with one-tap response functionality

## Technology Stack

- **Flutter SDK**: 3.5.4+
- **Language**: Dart (SDK ^3.5.4)
- **Android**: Kotlin, Gradle, compileSdk from Flutter config
- **Testing**: flutter_test, widget tests
- **Linting**: flutter_lints ^4.0.0

### Required Packages

- `telephony` or `flutter_sms` - SMS sending/receiving
- `geolocator` - Location services
- `permission_handler` - Runtime permissions (SMS, Location, Notifications)
- `flutter_local_notifications` - In-app notifications
- `url_launcher` - Google Maps integration
- `shared_preferences` or `sqflite` - Local storage for history
- `intl` - Date/time formatting

### Required Permissions (Android)

- `SEND_SMS` - Send location requests and responses
- `RECEIVE_SMS` - Detect incoming location requests
- `READ_SMS` - Parse location data from SMS
- `ACCESS_FINE_LOCATION` - Get precise GPS coordinates
- `ACCESS_COARSE_LOCATION` - Fallback location
- `POST_NOTIFICATIONS` (Android 13+) - Show in-app notifications
- `RECEIVE_BOOT_COMPLETED` - SMS listener persistence

## Critical Build Configuration

### Java Version Requirement

**CRITICAL**: This project requires Java 17. Gradle will fail with Java 11.

- Java 17 path configured in `android/gradle.properties`: `org.gradle.java.home=C:\\Program Files\\Eclipse Adoptium\\jdk-17.0.16.8-hotspot`
- If build fails with Java version errors, verify this path exists and update if needed
- Alternative Java 17 locations on this system: `C:\Program Files\Java\jdk-17\`

### Gradle Properties

- Memory allocation: `-Xmx4G -XX:MaxMetaspaceSize=2G` (configured for large projects)
- AndroidX enabled, Jetifier enabled for legacy library support

## Project Structure

```
lib/main.dart           # Single entry point, contains MyApp, MyHomePage widgets
android/                # Native Android wrapper
  app/build.gradle      # App-level config: namespace, compileSdk, minSdk from Flutter
  build.gradle          # Root config: repositories, build dir structure
test/widget_test.dart   # Widget testing with flutter_test
```

## Development Workflows

### Running the App

```bash
flutter run              # Hot reload enabled by default
flutter run --release    # Release build (debug signing currently)
```

### Building

```bash
flutter clean            # Clear build cache (use before major changes)
flutter pub get          # Fetch dependencies after pubspec.yaml changes
flutter build apk        # Android APK (debug signed)
flutter build appbundle  # Android App Bundle for Play Store
```

### Testing

```bash
flutter test                    # Run all tests
flutter test test/widget_test.dart  # Run specific test file
flutter analyze                 # Static analysis with flutter_lints rules
```

## Code Conventions

### Widget Architecture

- Stateless widgets for static UI (`MyApp`)
- Stateful widgets for interactive components (`MyHomePage`, `_MyHomePageState`)
- State updates via `setState()` - triggers rebuild of affected widgets only
- Widget constructors use `const` wherever possible for performance

### Material Design 3

- Theme configured via `ThemeData` with `ColorScheme.fromSeed()`
- Current seed color: `Colors.deepPurple`
- Uses `useMaterial3: true` - ensure M3 components are used

### File Organization Pattern

- Single `main.dart` for entry point and main widgets (current state)
- As project grows, organize by feature: `lib/features/[feature_name]/`
- Models, services, utilities should go in `lib/models/`, `lib/services/`, `lib/utils/`

### Testing Patterns

- Widget tests use `WidgetTester` from `flutter_test`
- Pattern: `pumpWidget()` → find elements → interact → `pump()` → verify
- Test files mirror lib structure: `lib/main.dart` → `test/widget_test.dart`

## Android-Specific Notes

### Native Integration

- Main activity: Kotlin class extending `FlutterActivity` (minimal boilerplate)
- Package name: `com.example.findmyfriends` - **TODO: Change for production**
- Application ID must be updated in `android/app/build.gradle` before release

### Manifest Configuration

- `FlutterActivity` configured for single-top launch mode
- Hardware acceleration enabled
- Window soft input mode: adjustResize
- Embedding version 2 (current Flutter standard)

## Common Issues & Solutions

### Build Failures

1. **Java version error**: Verify `android/gradle.properties` points to Java 17 installation
2. **Gradle sync issues**: Run `flutter clean` then `flutter pub get`
3. **Plugin errors**: Check `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` is generated

### Hot Reload Not Working

- Hot reload works for UI changes, not for:
  - Changes to `main()` function
  - Changes to global variables/constants initialization
  - Native code changes (Kotlin/Java)
- Use Hot Restart (`Shift+R` in terminal) for these cases

## Dependencies Management

- Add packages to `pubspec.yaml` under `dependencies` or `dev_dependencies`
- Run `flutter pub get` after changes
- `cupertino_icons` included for iOS-style icons (cross-platform use)

## Next Steps for Development

- Update application ID in `android/app/build.gradle` (line 12)
- Add release signing configuration for production builds
- Consider state management solution as app grows (Provider, Riverpod, Bloc)

## Implementation Roadmap

### Phase 1: Setup & Permissions

1. Add all required packages to `pubspec.yaml`
2. Configure Android permissions in `AndroidManifest.xml`
3. Set up permission request flows with `permission_handler`

### Phase 2: Core Features

1. **Compose Screen** (`lib/screens/compose_screen.dart`)
   - Phone number input with validation
   - Send SMS with "please send me your location"
2. **SMS Receiver** (`lib/services/sms_service.dart`)
   - Background SMS listener
   - Parse incoming requests
   - Trigger local notifications
3. **Location Service** (`lib/services/location_service.dart`)
   - Request permissions
   - Get current coordinates
   - Format for SMS transmission

### Phase 3: History & Integration

1. **History Screen** (`lib/screens/history_screen.dart`)
   - List view of location responses
   - Local storage (SQLite/SharedPreferences)
   - Date/time formatting
2. **Notifications Screen** (`lib/screens/notifications_screen.dart`)
   - Pending location requests
   - One-tap response action
3. **Google Maps Integration**
   - `url_launcher` with geo: scheme
   - Format: `geo:latitude,longitude?q=latitude,longitude`

### Phase 4: Polish

1. Navigation with BottomNavigationBar (3 tabs)
2. Empty states and error handling
3. SMS parsing edge cases
4. Background service optimization
