import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'theme/app_theme.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables gracefully (optional when using --dart-define)
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint(
      'Optional .env file not loaded (using --dart-define if configured): $e',
    );
  }

  // Initialize Firebase App
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Only pre-load user greeting cache if an authenticated session is active
  try {
    if (FirebaseAuth.instance.currentUser != null) {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('cached_user_name');
      if (cached != null && cached.isNotEmpty) {
        HomeScreen.cachedName = cached;
      }
    }
  } catch (e) {
    debugPrint('Failed to load cached name in main: $e');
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
        scaffoldBackgroundColor: AppTheme.surface,
        textTheme: GoogleFonts.manropeTextTheme(Theme.of(context).textTheme),
        colorScheme: const ColorScheme(
          brightness: Brightness.light,
          primary: AppTheme.primary,
          onPrimary: Colors.white,
          primaryContainer: AppTheme.primaryContainer,
          onPrimaryContainer: Colors.white,
          secondary: Color(0xFF2A6B2C),
          onSecondary: Colors.white,
          secondaryContainer: AppTheme.secondaryContainer,
          onSecondaryContainer: AppTheme.onSecondaryContainer,
          error: AppTheme.error,
          onError: AppTheme.onError,
          surface: AppTheme.surface,
          onSurface: AppTheme.onSurface,
          onSurfaceVariant: AppTheme.onSurfaceVariant,
        ),
      ),

      // Navigation Route Table with smooth, persistent fade transitions for bottom nav screens
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final WidgetBuilder builder = _getRouteBuilder(
          settings.name,
          settings.arguments,
        );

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

        return PageRouteBuilder(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(0.0, 0.05);
            const end = Offset.zero;
            const curve = Curves.easeOutCubic;

            final tween = Tween(
              begin: begin,
              end: end,
            ).chain(CurveTween(curve: curve));
            final offsetAnimation = animation.drive(tween);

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
        return (context) =>
            const _ProtectedRouteGate(child: MainHubScreen(initialIndex: 0));
      case '/scanner':
        return (context) => const _ProtectedRouteGate(child: ScannerScreen());
      case '/history':
        return (context) =>
            const _ProtectedRouteGate(child: MainHubScreen(initialIndex: 2));
      case '/guide':
        return (context) =>
            const _ProtectedRouteGate(child: MainHubScreen(initialIndex: 3));
      case '/privacy':
        return (context) => const PrivacyConsentScreen();
      case '/about':
        return (context) => const AboutScreen();
      case '/profile':
        return (context) => const _ProtectedRouteGate(child: ProfileScreen());
      default:
        return (context) => const SplashScreen();
    }
  }
}

/// Guards authenticated routes against direct URL / deep-link access without
/// privacy consent or a signed-in Firebase Auth session.
class _ProtectedRouteGate extends StatefulWidget {
  final Widget child;

  const _ProtectedRouteGate({required this.child});

  @override
  State<_ProtectedRouteGate> createState() => _ProtectedRouteGateState();
}

class _ProtectedRouteGateState extends State<_ProtectedRouteGate> {
  bool _checking = true;
  bool _allowed = false;

  @override
  void initState() {
    super.initState();
    _verifyAccess();
  }

  Future<void> _verifyAccess() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasConsented = prefs.getBool('hasConsentedToPrivacy') ?? false;
      if (!mounted) return;
      if (!hasConsented) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/privacy',
          (route) => false,
        );
        return;
      }

      User? user = FirebaseAuth.instance.currentUser;
      user ??= await FirebaseAuth.instance.authStateChanges().first.timeout(
        const Duration(seconds: 2),
        onTimeout: () => null,
      );

      if (!mounted) return;
      if (user == null) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        return;
      }

      setState(() {
        _allowed = true;
        _checking = false;
      });
    } catch (e) {
      debugPrint('Route guard check failed: $e');
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return widget.child;
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Center(
        child: _checking
            ? const CircularProgressIndicator(color: AppTheme.primary)
            : const SizedBox.shrink(),
      ),
    );
  }
}
