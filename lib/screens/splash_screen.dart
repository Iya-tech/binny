import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _progressController;
  late AnimationController _fadeController;
  late Animation<double> _progressAnim;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  Timer? _fadeTimer;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();

    // Progress bar animation
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _progressAnim = CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOut,
    );

    // Fade + slide in animation for brand content
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    _progressController.forward();

    // Stagger the brand elements appearing
    _fadeTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) _fadeController.forward();
    });

    // Navigate after animation completes
    _navTimer = Timer(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        final hasConsented = prefs.getBool('hasConsentedToPrivacy') ?? false;

        if (!mounted) return;

        if (!hasConsented) {
          Navigator.pushReplacementNamed(context, '/privacy');
          return;
        }

        // Wait briefly for Firebase Auth persistence hydration on web/cold start
        User? user = FirebaseAuth.instance.currentUser;
        user ??= await FirebaseAuth.instance.authStateChanges().first.timeout(
          const Duration(seconds: 2),
          onTimeout: () => null,
        );

        if (!mounted) return;
        if (user != null) {
          final cached = prefs.getString('cached_user_name');
          if (cached != null && cached.isNotEmpty) {
            HomeScreen.cachedName = cached;
          }
          Navigator.pushReplacementNamed(context, '/home');
        } else {
          Navigator.pushReplacementNamed(context, '/login');
        }
      } catch (e) {
        debugPrint('Splash navigation error: $e');
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/login');
        }
      }
    });
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _navTimer?.cancel();
    _progressController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Background decoration
          _buildBackgroundDecor(),

          // Main brand content
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 40),

                // Central brand identity
                FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: _buildBrandIdentity(),
                  ),
                ),

                // Progress feedback
                FadeTransition(
                  opacity: _fadeAnim,
                  child: _buildLoadingFooter(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundDecor() {
    return Stack(
      children: [
        // Top-right circle
        Positioned(
          top: -90,
          right: -90,
          child: Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0D631B).withValues(alpha: 0.07),
            ),
          ),
        ),
        // Bottom-left circle
        Positioned(
          bottom: -120,
          left: -80,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFACF4A4).withValues(alpha: 0.15),
            ),
          ),
        ),
        // Mid-left ghost icon
        Positioned(
          top: -40,
          right: -60,
          child: Opacity(
            opacity: 0.05,
            child: Icon(
              Icons.recycling,
              size: 350,
              color: const Color(0xFF0D631B),
            ),
          ),
        ),
        // Bottom ghost leaf
        Positioned(
          bottom: -50,
          left: -50,
          child: Opacity(
            opacity: 0.05,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationY(3.14159),
              child: const Icon(Icons.eco, size: 280, color: Color(0xFF0D631B)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBrandIdentity() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Logo Container with gradient
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF0A5215),
                  Color(0xFF2E7D32),
                  Color(0xFF3DA838),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: [0.0, 0.5, 1.0],
              ),
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D631B).withValues(alpha: 0.40),
                  blurRadius: 40,
                  spreadRadius: 0,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: const Color(0xFF0D631B).withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Center(
              child: Icon(Icons.eco_rounded, size: 56, color: Colors.white),
            ),
          ),

          const SizedBox(height: 28),

          // App Title
          Text(
            'Binny',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 54,
              fontWeight: FontWeight.w800,
              letterSpacing: -2.5,
              color: const Color(0xFF0D631B),
              height: 1.0,
            ),
          ),

          const SizedBox(height: 10),

          // Tagline badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFACF4A4).withValues(alpha: 0.60),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              'AI WASTE SEGREGATION',
              style: GoogleFonts.manrope(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
                color: const Color(0xFF0D631B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingFooter() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 56.0),
      child: Column(
        children: [
          // Animated progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AnimatedBuilder(
              animation: _progressAnim,
              builder: (context, child) {
                return Container(
                  width: 180,
                  height: 4,
                  color: const Color(0xFFD4EDD6),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _progressAnim.value,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0D631B), Color(0xFF4CAF50)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF2E7D32,
                            ).withValues(alpha: 0.50),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Status text (WCAG AA contrast)
          Text(
            'INITIALIZING AI MODELS',
            style: GoogleFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
              color: AppTheme.onSurfaceVariant.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}
