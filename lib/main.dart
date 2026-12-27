import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Import all screens for routing
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/privacy_consent_screen.dart';
import 'screens/about_screen.dart';
import 'screens/success_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/main_hub_screen.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables gracefully (optional when using --dart-define)
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint(
      "Optional .env file not loaded (using --dart-define if configured): $e",
    );
  }

  // Initialize Firebase App
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Pre-load user greeting cache synchronously before app starts to prevent visual glitching on cold start
  try {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('cached_user_name');
    if (cached != null && cached.isNotEmpty) {
      HomeScreen.cachedName = cached;
    }
  } catch (e) {
    debugPrint("Failed to load cached name in main: $e");
  }

  runApp(const BinnyApp());
}

class BinnyApp extends StatelessWidget {
  const BinnyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Binny',
      debugShowCheckedModeBanner: false,

      // Global Theme Configuration
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(
          0xFFF4F8F5,
        ), // high-contrast mint-white
        textTheme: GoogleFonts.manropeTextTheme(Theme.of(context).textTheme),
        colorScheme: const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFF0D631B),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFF2E7D32),
          onPrimaryContainer: Colors.white,
          secondary: Color(0xFF2A6B2C),
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFACF4A4),
          onSecondaryContainer: Color(0xFF307231),
          error: Color(0xFFBA1A1A),
          onError: Colors.white,
          surface: Color(
            0xFFF4F8F5,
          ), // Matching high-contrast mint-white surface
          onSurface: Color(0xFF1A1C1C),
          onSurfaceVariant: Color(0xFF40493D),
        ),
      ),

      // Navigation Route Table with smooth, persistent fade transitions for bottom nav screens
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final WidgetBuilder builder = _getRouteBuilder(
          settings.name,
          settings.arguments,
        );

        // If it is one of the primary bottom nav tabs, use a custom smooth fade transition
        // to prevent the persistent navbar from sliding off-screen or jumping.
        if (settings.name == '/home' ||
            settings.name == '/history' ||
            settings.name == '/guide') {
          return PageRouteBuilder(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) =>
                builder(context),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
            transitionDuration: const Duration(milliseconds: 150),
            reverseTransitionDuration: const Duration(milliseconds: 150),
          );
        }

        // Default custom route transition for other screens
        return PageRouteBuilder(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(0.0, 0.05); // subtle 5% slide up
            const end = Offset.zero;
            const curve = Curves.easeOutCubic; // cubic easing

            var tween = Tween(
              begin: begin,
              end: end,
            ).chain(CurveTween(curve: curve));
            var offsetAnimation = animation.drive(tween);

            return FadeTransition(
              opacity: animation,
              child: SlideTransition(position: offsetAnimation, child: child),
            );
          },
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 250),
        );
      },
    );
  }

  WidgetBuilder _getRouteBuilder(String? name, Object? arguments) {
    switch (name) {
      case '/':
      case '/splash':
        return (context) => const SplashScreen();
      case '/login':
        return (context) => const LoginScreen();
      case '/register':
        return (context) => const RegistrationScreen();
      case '/forgot-password':
        return (context) => const ForgotPasswordScreen();
      case '/reset-success':
        return (context) =>
            SuccessScreen(email: arguments is String ? arguments : '');
      case '/home':
        return (context) => const MainHubScreen(initialIndex: 0);
      case '/scanner':
        return (context) => const ScannerScreen();
      case '/history':
        return (context) => const MainHubScreen(initialIndex: 2);
      case '/guide':
        return (context) => const MainHubScreen(initialIndex: 3);
      case '/privacy':
        return (context) => const PrivacyConsentScreen();
      case '/about':
        return (context) => const AboutScreen();
      case '/profile':
        return (context) => const ProfileScreen();
      default:
        return (context) => const SplashScreen();
    }
  }
}
