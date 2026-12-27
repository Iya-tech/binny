import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';
import '../services/history_service.dart';
import '../services/gamification_service.dart';
import 'home_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _userName = "User";
  String _userEmail = "";
  int _totalScans = 0;
  bool _isLoading = true;

  // Gamification states
  int _totalPoints = 0;
  LevelInfo? _levelInfo;
  List<BadgeItem> _badges = [];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        if (mounted) {
          setState(() {
            _userEmail = user.email ?? "";
            _userName = HomeScreen.cachedName;
          });
        }

        final doc = await _firestore.collection('users').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          final fullName = doc.data()!['name'] as String? ?? "User";
          final firstName = fullName.trim().split(' ').first;
          if (mounted) {
            setState(() {
              _userName = fullName;
            });
          }
          // Cache first name locally for the Home greeting
          HomeScreen.cachedName = firstName.isNotEmpty ? firstName : "User";
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_user_name', HomeScreen.cachedName);
        }

        // Load historical scans for Eco-Tier calculation
        final history = await HistoryService.getHistory();
        final points = GamificationService.calculateTotalPoints(history);
        final levelInfo = GamificationService.getLevelInfo(points);
        final badges = await GamificationService.getBadges(history);

        if (mounted) {
          setState(() {
            _totalScans = history.length;
            _totalPoints = points;
            _levelInfo = levelInfo;
            _badges = badges;
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading profile: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Scrollable Primary Content
          SafeArea(
            top: false,
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  )
                : _auth.currentUser == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: BinnyResponsiveBody(
                        maxWidth: 420,
                        child: Container(
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: AppTheme.secondaryContainer.withValues(
                                    alpha: 0.5,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.person_outline_rounded,
                                  color: AppTheme.primary,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Sign in required',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Please log in to view your eco-progress, badges, and account settings.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.manrope(
                                  fontSize: 14,
                                  color: AppTheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: () =>
                                      Navigator.pushNamedAndRemoveUntil(
                                        context,
                                        '/login',
                                        (route) => false,
                                      ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text(
                                    'Go to Login',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: AppTheme.primary,
                    backgroundColor: Colors.white,
                    edgeOffset: 56 + topPadding,
                    onRefresh: _loadProfileData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        24,
                        56 + topPadding + 16,
                        24,
                        40,
                      ),
                      child: BinnyResponsiveBody(
                        maxWidth: 560,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Profile Header Card
                            _buildProfileHeaderCard(),

                            const SizedBox(height: 24),

                            // Gamified Eco-Impact Progress Card (grid)
                            _buildEcoImpactCard(),

                            const SizedBox(height: 24),

                            // Section Label
                            _buildSectionHeader("Account Information"),

                            const SizedBox(height: 12),

                            // Info Group Bento Card
                            _buildInfoGroup(),

                            const SizedBox(height: 24),

                            // Section Label
                            _buildSectionHeader("System & Preferences"),

                            const SizedBox(height: 12),

                            // Settings Group Bento Card
                            _buildSettingsGroup(),

                            const SizedBox(height: 32),

                            // Danger Zone Controls
                            _buildDangerZone(),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),

          // Universal Floating Top Bar
          const BinnyTopBar(titleText: 'Profile Settings'),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.manrope(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
          color: AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  Widget _buildProfileHeaderCard() {
    final firstLetter = _userName.isNotEmpty ? _userName[0].toUpperCase() : "U";

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // Monogram Avatar
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: AppTheme.leafGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                firstLetter,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          // User Metadata
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _userName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _userEmail,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    color: AppTheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEcoImpactCard() {
    if (_levelInfo == null) {
      return const SizedBox.shrink();
    }

    final levelInfo = _levelInfo!;
    final levelProgress = levelInfo.progressPercent;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white, // white container background
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: const Color(
            0xFFA3F69C,
          ).withValues(alpha: 0.4), // light green accent border
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.03),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ECOLOGICAL PROGRESS',
                style: GoogleFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF307231),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFACF4A4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_totalPoints ECO-PTS',
                  style: GoogleFonts.manrope(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF005312),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Level ${levelInfo.currentLevel}: ${levelInfo.rankName}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          // Custom linear progress indicator
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: levelProgress,
              minHeight: 10,
              backgroundColor: const Color(0xFFD4EDD6),
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${levelInfo.pointsInCurrentLevel} / ${levelInfo.pointsNeededForNextLevel} XP',
                style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
              Text(
                '$_totalScans solid scans',
                style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Badge Trophy Cabinet Header
          Row(
            children: [
              const Icon(Icons.stars, color: Color(0xFF307231), size: 16),
              const SizedBox(width: 8),
              Text(
                'TROPHY CABINET',
                style: GoogleFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF307231),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${_badges.where((b) => b.isUnlocked).length}/${_badges.length} unlocked',
                  style: GoogleFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF005312),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 3x2 Badge Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _badges.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio:
                  0.78, // taller grid cells to accommodate badge labels on small screens
            ),
            itemBuilder: (context, index) {
              final badge = _badges[index];
              return _buildBadgeCabinetItem(badge);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeCabinetItem(BadgeItem badge) {
    return GestureDetector(
      onTap: () => _showBadgeDetailsSheet(badge),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              // Badge Outer Shadow/Glow
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: badge.isUnlocked
                      ? [
                          BoxShadow(
                            color: badge.color.withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
              ),
              // Main circular emblem
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: badge.isUnlocked
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            badge.color.withValues(alpha: 0.8),
                            badge.color,
                          ],
                        )
                      : null,
                  color: badge.isUnlocked
                      ? null
                      : const Color(
                          0xFFE0EAE2,
                        ), // light gray container for locked status
                  border: Border.all(
                    color: badge.isUnlocked
                        ? Colors.white.withValues(alpha: 0.4)
                        : AppTheme.outlineVariant.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Icon(
                    badge.icon,
                    color: badge.isUnlocked
                        ? Colors.white
                        : AppTheme.onSurfaceVariant.withValues(alpha: 0.4),
                    size: 24,
                  ),
                ),
              ),
              // Padlock Overlay for locked badges
              if (!badge.isUnlocked)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock,
                      size: 10,
                      color: AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Badge Label
          Text(
            badge.name,
            style: GoogleFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: badge.isUnlocked
                  ? AppTheme.onSurface
                  : AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  void _showBadgeDetailsSheet(BadgeItem badge) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (BuildContext context) {
        final progressPercent = (badge.currentProgress / badge.targetProgress)
            .clamp(0.0, 1.0);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(36),
              ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(36),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                24,
                16,
                24,
                24 + MediaQuery.of(context).padding.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Bottom sheet drag indicator
                    Container(
                      width: 48,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.onSurfaceVariant.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Badge Giant glowing icon
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Soft pulsing halo
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badge.isUnlocked
                                ? badge.color.withValues(alpha: 0.15)
                                : Colors.black.withValues(alpha: 0.03),
                          ),
                        ),
                        // Inner ring
                        Container(
                          width: 98,
                          height: 98,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badge.isUnlocked
                                ? badge.color.withValues(alpha: 0.25)
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                        // Main badge container
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: badge.isUnlocked
                                  ? [
                                      badge.color.withValues(alpha: 0.8),
                                      badge.color,
                                    ]
                                  : [
                                      Colors.grey.shade400,
                                      Colors.grey.shade600,
                                    ],
                            ),
                            boxShadow: badge.isUnlocked
                                ? [
                                    BoxShadow(
                                      color: badge.color.withValues(alpha: 0.4),
                                      blurRadius: 24,
                                      offset: const Offset(0, 8),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Icon(
                              badge.isUnlocked
                                  ? badge.icon
                                  : Icons.lock_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Badge Title
                    Text(
                      badge.name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Status Tag
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: badge.isUnlocked
                            ? const Color(0xFFACF4A4).withValues(alpha: 0.35)
                            : AppTheme.outlineVariant.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badge.isUnlocked ? 'UNLOCKED' : 'LOCKED',
                        style: GoogleFonts.manrope(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          color: badge.isUnlocked
                              ? const Color(0xFF005312)
                              : AppTheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Badge description
                    Text(
                      badge.description,
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        height: 1.6,
                        color: AppTheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),

                    // Milestone tracking card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppTheme.outlineVariant.withValues(
                            alpha: 0.15,
                          ),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MILESTONE PROGRESS',
                            style: GoogleFonts.manrope(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: AppTheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            badge.criteria,
                            style: GoogleFonts.manrope(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progressPercent,
                              minHeight: 8,
                              backgroundColor: const Color(0xFFD4EDD6),
                              color: badge.isUnlocked
                                  ? badge.color
                                  : AppTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Progress',
                                style: GoogleFonts.manrope(
                                  fontSize: 12,
                                  color: AppTheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                '${badge.currentProgress} / ${badge.targetProgress}',
                                style: GoogleFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Action Button
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: double.infinity,
                        height: 58,
                        decoration: BoxDecoration(
                          gradient: AppTheme.leafGradient,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.25),
                              offset: const Offset(0, 8),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            'Got it',
                            style: GoogleFonts.manrope(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ),
        );
      },
    );
  }

  Widget _buildInfoGroup() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.03),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.person_outline_rounded,
            title: "Display Name",
            subtitle: _userName,
            onTap: _showEditNameDialog,
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.email_outlined,
            title: "Email Address",
            subtitle: _userEmail,
            isClickable: false,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.03),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.lock_outline_rounded,
            title: "Change Password",
            subtitle: "Send password reset instructions via email",
            onTap: _sendPasswordResetEmail,
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: "Privacy & Consent Settings",
            subtitle: "Review guidelines and consent parameters",
            onTap: () => Navigator.pushNamed(context, '/privacy'),
          ),
        ],
      ),
    );
  }

  Widget _buildDangerZone() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.03),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.logout_rounded,
            title: "Log Out",
            subtitle: "Log out of your active session",
            iconColor: AppTheme.primary,
            titleColor: AppTheme.primary,
            onTap: () => _showSignoutConfirmationDialog(context),
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.delete_forever_rounded,
            title: "Delete Account",
            subtitle: "Permanently delete your profile and logs",
            iconColor: const Color(0xFFBA1A1A),
            titleColor: const Color(0xFFBA1A1A),
            onTap: () => _showDeleteAccountDialog(context),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 64,
      endIndent: 24,
      color: AppTheme.outlineVariant.withValues(alpha: 0.08),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    bool isClickable = true,
    Color? iconColor,
    Color? titleColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isClickable ? onTap : null,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (iconColor ?? AppTheme.onSurfaceVariant).withValues(
                    alpha: 0.06,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: iconColor ?? AppTheme.onSurfaceVariant,
                  size: 22,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: titleColor ?? AppTheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.manrope(
                        fontSize: 12,
                        color: AppTheme.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              if (isClickable) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppTheme.onSurfaceVariant.withValues(alpha: 0.3),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Displays custom edit name popup
  Future<void> _showEditNameDialog() async {
    final controller = TextEditingController(text: _userName);
    final focusNode = FocusNode();
    String? nameError;
    // Store a reference to StatefulBuilder's setState so the listener can trigger it.
    StateSetter? dialogSetState;
    focusNode.addListener(() {
      dialogSetState?.call(() {});
    });

    await showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (builderContext, setStateBuilder) {
            dialogSetState = setStateBuilder;

            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Dialog(
                backgroundColor: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 32,
                        offset: const Offset(0, 16),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Update Name',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                          color: AppTheme.onSurface,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: nameError != null
                                ? AppTheme.error.withValues(alpha: 0.65)
                                : focusNode.hasFocus
                                ? AppTheme.primary
                                : AppTheme.outlineVariant.withValues(
                                    alpha: 0.3,
                                  ),
                            width: 1.5,
                          ),
                          boxShadow: [
                            if (focusNode.hasFocus && nameError == null)
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              )
                            else
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.02),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                          ],
                        ),
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) {
                            if (nameError != null) {
                              setStateBuilder(() => nameError = null);
                            }
                          },
                          style: GoogleFonts.manrope(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Enter your name',
                            hintStyle: GoogleFonts.manrope(
                              color: AppTheme.onSurfaceVariant.withValues(
                                alpha: 0.4,
                              ),
                              fontSize: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                          ),
                        ),
                      ),
                      if (nameError != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppTheme.error,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                nameError!,
                                style: GoogleFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => Navigator.pop(dialogContext),
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceContainerHigh
                                      .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.outlineVariant.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Cancel',
                                    style: GoogleFonts.manrope(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.onSurfaceVariant,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final newName = controller.text.trim();
                                if (newName.isEmpty) {
                                  setStateBuilder(
                                    () => nameError = 'Name cannot be empty.',
                                  );
                                  return;
                                }
                                if (newName.length < 2 ||
                                    newName.contains(RegExp(r'[0-9]'))) {
                                  setStateBuilder(
                                    () => nameError =
                                        'Min 2 letters, no numbers allowed.',
                                  );
                                  return;
                                }

                                Navigator.pop(dialogContext);
                                setState(() {
                                  _isLoading = true;
                                });
                                try {
                                  final user = _auth.currentUser;
                                  if (user != null) {
                                    // Update Auth profile
                                    await user.updateDisplayName(newName);

                                    // Merge into Firestore document safely
                                    await _firestore
                                        .collection('users')
                                        .doc(user.uid)
                                        .set({
                                          'name': newName,
                                        }, SetOptions(merge: true));

                                    // Cache first name for Home greeting
                                    final firstName = newName.split(' ').first;
                                    HomeScreen.cachedName = firstName;
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setString(
                                      'cached_user_name',
                                      firstName,
                                    );

                                    if (mounted) {
                                      setState(() {
                                        _userName = newName;
                                      });
                                    }

                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Display name updated successfully!',
                                            style: GoogleFonts.manrope(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          backgroundColor: AppTheme.primary,
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    }
                                  }
                                } catch (e) {
                                  debugPrint("Failed to update name: $e");
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Failed to update display name. Please try again.',
                                          style: GoogleFonts.manrope(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        backgroundColor: AppTheme.error,
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        margin: const EdgeInsets.all(16),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() {
                                      _isLoading = false;
                                    });
                                  }
                                }
                              },
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  gradient: AppTheme.leafGradient,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.primary.withValues(
                                        alpha: 0.2,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    'Save',
                                    style: GoogleFonts.manrope(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    controller.dispose();
    focusNode.dispose();
  }

  // Sends password reset link email
  Future<void> _sendPasswordResetEmail() async {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.6),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Reset Password',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      color: AppTheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'We will dispatch a password reset secure link to your registered email address:\n\n$_userEmail',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      color: AppTheme.onSurfaceVariant,
                      height: 1.6,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceContainerHigh.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.outlineVariant.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.manrope(
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.pop(context);
                            try {
                              await _auth.sendPasswordResetEmail(
                                email: _userEmail,
                              );
                              if (mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Password reset email sent successfully! Please check your inbox.',
                                      style: GoogleFonts.manrope(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: AppTheme.primary,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    margin: const EdgeInsets.all(16),
                                  ),
                                );
                              }
                            } catch (e) {
                              debugPrint("Failed to reset password: $e");
                              if (mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to send reset email. Please try again later.',
                                      style: GoogleFonts.manrope(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: AppTheme.error,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    margin: const EdgeInsets.all(16),
                                  ),
                                );
                              }
                            }
                          },
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: AppTheme.leafGradient,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                'Send',
                                style: GoogleFonts.manrope(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Confirm Sign out
  void _showSignoutConfirmationDialog(BuildContext parentContext) {
    final navigator = Navigator.of(parentContext);
    showDialog(
      context: parentContext,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (BuildContext dialogContext) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.6),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Log Out',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      color: AppTheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Are you sure you want to log out of Binny?',
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      color: AppTheme.onSurfaceVariant,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(dialogContext),
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceContainerHigh.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.outlineVariant.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.manrope(
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            Navigator.pop(dialogContext);
                            if (mounted) {
                              setState(() {
                                _isLoading = true;
                              });
                            }
                            // Clear cached greeting before signing out
                            HomeScreen.cachedName = "User";
                            try {
                              final prefs =
                                  await SharedPreferences.getInstance();
                              await prefs.remove('cached_user_name');
                            } catch (e) {
                              debugPrint("Failed to clear prefs: $e");
                            }
                            await _auth.signOut();
                            if (mounted) {
                              navigator.pushNamedAndRemoveUntil(
                                '/login',
                                (route) => false,
                              );
                            }
                          },
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: AppTheme.leafGradient,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                'Yes, Logout',
                                style: GoogleFonts.manrope(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Account Deletion Dialog with Password Verification
  Future<void> _showDeleteAccountDialog(BuildContext parentContext) async {
    final messenger = ScaffoldMessenger.of(parentContext);
    final navigator = Navigator.of(parentContext);
    final passwordController = TextEditingController();
    bool isObscure = true;
    String? passwordError;
    bool isSubmitting = false;

    await showDialog(
      context: parentContext,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (builderContext, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Dialog(
                backgroundColor: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 32,
                        offset: const Offset(0, 16),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Delete Account',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                            color: const Color(0xFFBA1A1A),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Warning: This action is permanent and irreversible. Your profile, local search/scan history, and progress will be completely deleted from this device and our servers.',
                          style: GoogleFonts.manrope(
                            fontSize: 14,
                            color: AppTheme.onSurfaceVariant,
                            height: 1.6,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Password input field label
                        Text(
                          'Confirm Password',
                          style: GoogleFonts.manrope(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: AppTheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Password input field
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: passwordError != null
                                  ? AppTheme.error.withValues(alpha: 0.6)
                                  : AppTheme.outlineVariant.withValues(
                                      alpha: 0.30,
                                    ),
                              width: 1.5,
                            ),
                            boxShadow: [
                              if (passwordError != null)
                                BoxShadow(
                                  color: AppTheme.error.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 2),
                                )
                              else
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                            ],
                          ),
                          child: TextField(
                            controller: passwordController,
                            obscureText: isObscure,
                            style: GoogleFonts.manrope(
                              color: AppTheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Enter your password',
                              hintStyle: GoogleFonts.manrope(
                                color: AppTheme.onSurfaceVariant.withValues(
                                  alpha: 0.40,
                                ),
                                fontSize: 14,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  isObscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: AppTheme.onSurfaceVariant.withValues(
                                    alpha: 0.40,
                                  ),
                                  size: 20,
                                ),
                                onPressed: () {
                                  setDialogState(() {
                                    isObscure = !isObscure;
                                  });
                                },
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                            ),
                          ),
                        ),
                        if (passwordError != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppTheme.error,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  passwordError!,
                                  style: GoogleFonts.manrope(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: isSubmitting
                                    ? null
                                    : () => Navigator.pop(dialogContext),
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceContainerHigh
                                        .withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.outlineVariant.withValues(
                                        alpha: 0.2,
                                      ),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Cancel',
                                      style: GoogleFonts.manrope(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.onSurfaceVariant,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GestureDetector(
                                onTap: isSubmitting
                                    ? null
                                    : () async {
                                        final password =
                                            passwordController.text;
                                        if (password.isEmpty) {
                                          setDialogState(() {
                                            passwordError =
                                                'Password is required to confirm deletion.';
                                          });
                                          return;
                                        }

                                        setDialogState(() {
                                          isSubmitting = true;
                                          passwordError = null;
                                        });

                                        try {
                                          final user = _auth.currentUser;
                                          if (user != null &&
                                              user.email != null) {
                                            // 1. Reauthenticate first
                                            final credential =
                                                EmailAuthProvider.credential(
                                                  email: user.email!,
                                                  password: password,
                                                );
                                            await user
                                                .reauthenticateWithCredential(
                                                  credential,
                                                );

                                            final uid = user.uid;

                                            // 2. Delete user Firestore record
                                            await _firestore
                                                .collection('users')
                                                .doc(uid)
                                                .delete();

                                            // Delete user feedback submissions in Firestore
                                            try {
                                              final feedbackQuery =
                                                  await _firestore
                                                      .collection('feedbacks')
                                                      .where(
                                                        'userId',
                                                        isEqualTo: uid,
                                                      )
                                                      .get();
                                              for (var doc
                                                  in feedbackQuery.docs) {
                                                await doc.reference.delete();
                                              }
                                            } catch (e) {
                                              debugPrint(
                                                "Error deleting user feedbacks: $e",
                                              );
                                            }

                                            // Delete user scanned photos in Firebase Storage
                                            try {
                                              final storageRef = FirebaseStorage
                                                  .instance
                                                  .ref()
                                                  .child('scans/$uid');
                                              final listResult =
                                                  await storageRef.listAll();
                                              for (var item
                                                  in listResult.items) {
                                                await item.delete();
                                              }
                                            } catch (e) {
                                              debugPrint(
                                                "Error deleting user scans from storage: $e",
                                              );
                                            }

                                            // 3. Clear local scan history & RA 9003 count
                                            await HistoryService.clearHistory();
                                            await GamificationService.clearRa9003ViewCount();

                                            // 4. Delete active Firebase auth user
                                            await user.delete();

                                            // 5. Reset Greeting & Clear Shared Preferences Cache
                                            HomeScreen.cachedName = "User";
                                            final prefs =
                                                await SharedPreferences.getInstance();
                                            await prefs.remove(
                                              'cached_user_name',
                                            );

                                            // Close dialog
                                            if (dialogContext.mounted) {
                                              Navigator.pop(dialogContext);
                                            }

                                            if (mounted) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Your account was successfully deleted.',
                                                    style: GoogleFonts.manrope(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  backgroundColor: const Color(
                                                    0xFFBA1A1A,
                                                  ),
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                  margin: const EdgeInsets.all(
                                                    16,
                                                  ),
                                                ),
                                              );
                                              navigator.pushNamedAndRemoveUntil(
                                                '/login',
                                                (route) => false,
                                              );
                                            }
                                          }
                                        } on FirebaseAuthException catch (e) {
                                          debugPrint(
                                            "Firebase Auth delete error: $e",
                                          );
                                          String errorMsg =
                                              'Failed to delete account. Please try again.';
                                          if (e.code == 'wrong-password' ||
                                              e.code == 'invalid-credential') {
                                            errorMsg =
                                                'Incorrect password. Please try again.';
                                          } else if (e.code ==
                                              'requires-recent-login') {
                                            errorMsg =
                                                'This action requires a recent authentication. Please sign out and sign in again to verify your identity.';
                                          } else if (e.message != null) {
                                            errorMsg = e.message!;
                                          }
                                          setDialogState(() {
                                            passwordError = errorMsg;
                                            isSubmitting = false;
                                          });
                                        } catch (e) {
                                          debugPrint(
                                            "Account deletion failed: $e",
                                          );
                                          setDialogState(() {
                                            passwordError =
                                                'Account deletion failed. Please try again.';
                                            isSubmitting = false;
                                          });
                                        }
                                      },
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFBA1A1A),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFFBA1A1A,
                                        ).withValues(alpha: 0.2),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            'Delete',
                                            style: GoogleFonts.manrope(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              fontSize: 14,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    passwordController.dispose();
  }
}
