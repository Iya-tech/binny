import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';
import '../widgets/binny_bottom_nav.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';
import '../services/history_service.dart';
import '../services/gamification_service.dart';
import 'scan_result_screen.dart';

class HomeScreen extends StatefulWidget {
  static String cachedName = "User";
  final bool hideBottomNav;
  final void Function(int index, {String? historyCategory})? onSwitchTab;
  final Future<void> Function()? onOpenScanner;

  const HomeScreen({
    super.key,
    this.hideBottomNav = false,
    this.onSwitchTab,
    this.onOpenScanner,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late String _userName;
  late AnimationController _heroAnimController;
  late Animation<double> _heroFade;
  late Animation<Offset> _heroSlide;

  int _bioCount = 0;
  int _nonBioCount = 0;
  int _recyclableCount = 0;
  int _hazardousCount = 0;

  // Gamification & history state
  int _totalPoints = 0;
  int _streakDays = 0;
  LevelInfo? _levelInfo;
  List<HistoryItem> _recentScans = [];

  int get _totalScans =>
      _bioCount + _nonBioCount + _recyclableCount + _hazardousCount;

  @override
  void initState() {
    super.initState();
    _userName = HomeScreen.cachedName;
    _fetchUserName();
    _fetchCategoryCounts();
    HistoryService.changeNotifier.addListener(_onHistoryChanged);

    _heroAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _heroFade = CurvedAnimation(
      parent: _heroAnimController,
      curve: Curves.easeOut,
    );
    _heroSlide = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _heroAnimController, curve: Curves.easeOut),
        );
    _heroAnimController.forward();
  }

  void _onHistoryChanged() {
    _fetchCategoryCounts();
  }

  @override
  void dispose() {
    HistoryService.changeNotifier.removeListener(_onHistoryChanged);
    _heroAnimController.dispose();
    super.dispose();
  }

  Future<void> _fetchCategoryCounts() async {
    final history = await HistoryService.getHistory();
    int bio = 0, nonBio = 0, recy = 0, haz = 0;
    for (var item in history) {
      final cat = AppTheme.normalizeCategory(item.category);
      if (cat == 'BIODEGRADABLE') {
        bio++;
      } else if (cat == 'NON-BIODEGRADABLE') {
        nonBio++;
      } else if (cat == 'RECYCLABLE') {
        recy++;
      } else if (cat == 'HAZARDOUS') {
        haz++;
      }
    }
    final points = await GamificationService.getPersistentTotalPoints(history);
    final levelInfo = GamificationService.getLevelInfo(points);
    final streak = GamificationService.calculateCurrentStreak(history);
    if (mounted) {
      setState(() {
        _bioCount = bio;
        _nonBioCount = nonBio;
        _recyclableCount = recy;
        _hazardousCount = haz;
        _totalPoints = points;
        _levelInfo = levelInfo;
        _streakDays = streak;
        _recentScans = history.take(3).toList();
      });
    }
  }

  Future<void> _fetchUserName() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        if (user.displayName != null && user.displayName!.isNotEmpty) {
          final firstName = user.displayName!.split(' ').first;
          _updateUserName(firstName);
        }

        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 8));
        if (doc.exists && doc.data() != null) {
          final fullName = doc.data()!['name']?.toString().trim() ?? 'User';
          final firstName = fullName.split(' ').first;
          if (firstName.isNotEmpty) {
            _updateUserName(firstName);
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching user name: $e");
    }
  }

  void _updateUserName(String name) async {
    HomeScreen.cachedName = name;
    if (mounted) {
      setState(() {
        _userName = name;
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_user_name', name);
    } catch (e) {
      debugPrint("Error saving cached name: $e");
    }
  }

  Future<void> _handleScanNavigation() async {
    if (widget.onOpenScanner != null) {
      await widget.onOpenScanner!();
      _fetchCategoryCounts();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final hasConsented = prefs.getBool('hasConsentedToPrivacy') ?? false;

    if (!mounted) return;
    if (hasConsented) {
      await Navigator.pushNamed(context, '/scanner');
    } else {
      await Navigator.pushNamed(context, '/privacy');
    }
    _fetchCategoryCounts();
  }

  Future<void> _handleRefresh() async {
    await Future.wait([_fetchUserName(), _fetchCategoryCounts()]);
  }

  void _navigateToTab(int index, {String? historyCategory}) {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(index, historyCategory: historyCategory);
      return;
    }
    if (index == 2) {
      Navigator.pushNamed(context, '/history');
    } else if (index == 3) {
      Navigator.pushNamed(context, '/guide');
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Scrollable Primary Content
          SafeArea(
            top: false,
            child: FadeTransition(
              opacity: _heroFade,
              child: SlideTransition(
                position: _heroSlide,
                child: RefreshIndicator(
                  color: AppTheme.primary,
                  backgroundColor: Colors.white,
                  edgeOffset: 56 + topPadding,
                  onRefresh: _handleRefresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      56 + topPadding + 20,
                      20,
                      104 + bottomPadding + 20,
                    ),
                    child: BinnyResponsiveBody(
                      maxWidth: 560,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Personalized Greeting Section
                          _buildGreeting(),

                          const SizedBox(height: 16),

                          // Mini Level & XP Progress Card
                          _buildMiniLevelCard(),

                          const SizedBox(height: 14),

                          _buildHeroCard(),

                          const SizedBox(height: 16),

                          // Secondary Navigation Grid (History & Guide)
                          _buildActionGrid(context),

                          if (_recentScans.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            _buildSectionHeader(
                              'Recent Scans',
                              actionLabel: 'View all',
                              onActionTap: () => _navigateToTab(2),
                            ),
                            const SizedBox(height: 14),
                            _buildRecentScansSection(),
                          ],

                          const SizedBox(height: 28),

                          // Impact Dashboard Label
                          _buildSectionHeader('Your Eco Impact'),

                          const SizedBox(height: 14),

                          // Total Scans Card
                          _buildFloatingTotalScansCard(),

                          const SizedBox(height: 22),

                          _buildSectionHeader('Waste Breakdown'),

                          const SizedBox(height: 14),

                          // Waste Breakdown Bento Grid
                          _buildCategoryGrid(),

                          const SizedBox(height: 18),

                          // Daily Sustainability Tip
                          _buildTipCard(),

                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Universal Floating Top Bar
          BinnyTopBar(
            showLogo: true,
            forceHideBackButton: true,
            actions: [
              _buildTopBarAction(
                icon: Icons.info_outline_rounded,
                tooltip: 'About Binny',
                onTap: () => Navigator.pushNamed(context, '/about'),
              ),
              _buildTopBarAction(
                icon: Icons.person_rounded,
                tooltip: 'Profile & Badges',
                onTap: () async {
                  await Navigator.pushNamed(context, '/profile');
                  _fetchUserName();
                  _fetchCategoryCounts();
                },
              ),
              const SizedBox(width: 4),
            ],
          ),

          // Shared Floating Navigation
          if (!widget.hideBottomNav)
            BinnyBottomNav(activeIndex: 0, onReturn: _fetchCategoryCounts),
        ],
      ),
    );
  }

  Widget _buildTopBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: AppTheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, color: AppTheme.primary, size: 20),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    String title, {
    String? actionLabel,
    VoidCallback? onActionTap,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.onSurface,
              letterSpacing: -0.5,
            ),
          ),
        ),
        if (actionLabel != null && onActionTap != null)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onActionTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      actionLabel,
                      style: GoogleFonts.manrope(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: AppTheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hello, $_userName!',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            color: AppTheme.onSurface,
            height: 1.1,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Ready to make an impact today?',
          style: GoogleFonts.manrope(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppTheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.secondaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.eco_rounded,
                    size: 14,
                    color: Color(0xFF307231),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _totalScans == 0
                        ? 'Start your eco journey'
                        : '$_totalScans item${_totalScans == 1 ? '' : 's'} sorted',
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF307231),
                    ),
                  ),
                ],
              ),
            ),
            if (_streakDays > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE0B2).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.whatshot_rounded,
                      size: 14,
                      color: Color(0xFFE65100),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$_streakDays day${_streakDays == 1 ? '' : 's'} streak',
                      style: GoogleFonts.manrope(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFE65100),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniLevelCard() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      child: _levelInfo == null
          ? const SizedBox(width: double.infinity, height: 0)
          : Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFFACF4A4).withValues(alpha: 0.55),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.07),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () async {
                    await Navigator.pushNamed(context, '/profile');
                    _fetchUserName();
                    _fetchCategoryCounts();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        // Level badge
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0A5215), Color(0xFF3DA838)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              'L${_levelInfo!.currentLevel}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Rank info column
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _levelInfo!.rankName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.onSurface,
                                        letterSpacing: -0.3,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Points pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFFACF4A4,
                                      ).withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '$_totalPoints pts',
                                      style: GoogleFonts.manrope(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF005312),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // XP progress bar
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: _levelInfo!.progressPercent,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFD4EDD6),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF1B7A28),
                                      ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              // XP label / next rank hint
                              Text(
                                _levelInfo!.currentLevel >= 4
                                    ? 'Max Rank Achieved!'
                                    : '${_levelInfo!.pointsInCurrentLevel} / ${_levelInfo!.pointsNeededForNextLevel} XP  →  ${['', 'Waste Warrior', 'Green Ambassador', 'Eco Sentinel'][_levelInfo!.currentLevel]}',
                                style: GoogleFonts.manrope(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.onSurfaceVariant.withValues(
                                    alpha: 0.78,
                                  ),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppTheme.onSurfaceVariant.withValues(
                            alpha: 0.4,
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

  Widget _buildHeroCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A5215), Color(0xFF1B7A28), Color(0xFF3DA838)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.35),
            blurRadius: 32,
            spreadRadius: 0,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _handleScanNavigation,
          borderRadius: BorderRadius.circular(32),
          splashColor: Colors.white.withValues(alpha: 0.14),
          child: Stack(
            children: [
              // Decorative background circles
              Positioned(
                top: -40,
                right: -40,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Positioned(
                bottom: -60,
                right: 40,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                right: -20,
                child: Opacity(
                  opacity: 0.08,
                  child: Transform.rotate(
                    angle: 0.3,
                    child: const Icon(
                      Icons.eco,
                      size: 160,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Camera icon badge
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Scan Waste',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'AI-powered waste classification. Point, scan, and know which bin it belongs in.',
                      style: GoogleFonts.manrope(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.85),
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildHeroButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroButton() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Start Scanning',
            style: GoogleFonts.manrope(
              color: AppTheme.primary,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
              size: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildActionCard(
            icon: Icons.history_rounded,
            title: 'History',
            subtitle: 'Your scan logs',
            gradientColors: AppTheme.recyclableGradientColors,
            onTap: () => _navigateToTab(2),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _buildActionCard(
            icon: Icons.menu_book_rounded,
            title: 'Guide',
            subtitle: 'How to sort waste',
            gradientColors: AppTheme.bioGradientColors,
            onTap: () => _navigateToTab(3),
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: gradientColors[0].withValues(alpha: 0.30),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: AppTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: GoogleFonts.manrope(
                    color: AppTheme.onSurfaceVariant.withValues(alpha: 0.7),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentScansSection() {
    return Column(
      children: _recentScans.map((item) {
        final catColor = AppTheme.getCategoryColor(item.category);
        final catIcon = AppTheme.getCategoryIcon(item.category);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: catColor.withValues(alpha: 0.12),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  final result = ScanResult(
                    name: item.name,
                    category: item.category,
                    description: item.description,
                    icon: catIcon,
                    categoryColor: catColor,
                    tip: item.description,
                    preparationSteps: item.preparationSteps,
                    secondaryTips: item.secondaryTips,
                  );
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ScanResultScreen(
                        result: result,
                        photo: XFile(
                          item.imagePath.isEmpty
                              ? 'placeholder'
                              : item.imagePath,
                        ),
                        fromHistory: true,
                        historyItem: item,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _buildRecentThumbnail(
                          item.imagePath,
                          catColor,
                          catIcon,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: catColor.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    AppTheme.getCategoryDisplayName(
                                      item.category,
                                    ),
                                    style: GoogleFonts.manrope(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: catColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.onSurfaceVariant.withValues(
                          alpha: 0.45,
                        ),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecentThumbnail(String path, Color catColor, IconData catIcon) {
    final fallback = Container(
      width: 48,
      height: 48,
      color: catColor.withValues(alpha: 0.10),
      child: Icon(catIcon, color: catColor, size: 22),
    );
    if (path.isEmpty) return fallback;
    if (kIsWeb || path.startsWith('http') || path.startsWith('blob:')) {
      return Image.network(
        path,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return Image.file(
      File(path),
      width: 48,
      height: 48,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildCategoryGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildFloatingCategoryCard(
                icon: Icons.compost_rounded,
                categoryKey: 'BIODEGRADABLE',
                fullTitle: 'BIODEGRADABLE',
                count: _bioCount,
                gradientColors: AppTheme.bioGradientColors,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildFloatingCategoryCard(
                icon: Icons.delete_forever_rounded,
                categoryKey: 'NON-BIODEGRADABLE',
                fullTitle: 'NON-BIODEGRADABLE',
                count: _nonBioCount,
                gradientColors: AppTheme.nonBioGradientColors,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildFloatingCategoryCard(
                icon: Icons.recycling_rounded,
                categoryKey: 'RECYCLABLE',
                fullTitle: 'RECYCLABLE',
                count: _recyclableCount,
                gradientColors: AppTheme.recyclableGradientColors,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildFloatingCategoryCard(
                icon: Icons.warning_amber_rounded,
                categoryKey: 'HAZARDOUS',
                fullTitle: 'HAZARDOUS',
                count: _hazardousCount,
                gradientColors: AppTheme.hazardousGradientColors,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFloatingCategoryCard({
    required IconData icon,
    required String categoryKey,
    required String fullTitle,
    required int count,
    required List<Color> gradientColors,
  }) {
    final int percent = _totalScans > 0
        ? ((count / _totalScans) * 100).round()
        : 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigateToTab(2, historyCategory: categoryKey),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: gradientColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: gradientColors[0].withValues(alpha: 0.30),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    if (_totalScans > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: gradientColors[0].withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '$percent%',
                          style: GoogleFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: gradientColors[0],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '$count',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.onSurface,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fullTitle,
                    style: GoogleFonts.manrope(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: gradientColors[0],
                    ),
                    maxLines: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  count == 1 ? 'scan' : 'scans',
                  style: GoogleFonts.manrope(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingTotalScansCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A5215), Color(0xFF1B7A28)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: -30,
            child: Icon(
              Icons.forest_rounded,
              size: 120,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.30),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.stars_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TOTAL SCANS',
                          style: GoogleFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$_totalScans',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 42,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.0,
                          ),
                        ),
                        Text(
                          'waste item${_totalScans == 1 ? '' : 's'} classified',
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_totalScans > 0) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 8,
                    child: Row(
                      children: [
                        if (_bioCount > 0)
                          Expanded(
                            flex: _bioCount,
                            child: Container(color: const Color(0xFFACF4A4)),
                          ),
                        if (_recyclableCount > 0)
                          Expanded(
                            flex: _recyclableCount,
                            child: Container(color: const Color(0xFF64B5F6)),
                          ),
                        if (_nonBioCount > 0)
                          Expanded(
                            flex: _nonBioCount,
                            child: Container(color: const Color(0xFFEF5350)),
                          ),
                        if (_hazardousCount > 0)
                          Expanded(
                            flex: _hazardousCount,
                            child: Container(color: const Color(0xFFFFB74D)),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTipCard() {
    final tips = [
      const _EcoTip(
        title: 'RINSE & RECYCLE',
        description:
            'Rinse food containers before recycling to prevent contamination of entire batches.',
        icon: Icons.wash_rounded,
        color: Color(0xFF1565C0),
      ),
      const _EcoTip(
        title: 'SEGREGATION AT SOURCE',
        description:
            'Always segregate at the source: biodegradable, recyclable, and residual.',
        icon: Icons.account_tree_outlined,
        color: Color(0xFF2E7D32),
      ),
      const _EcoTip(
        title: 'AVOID SINGLE-USE',
        description:
            'Single-use plastics take 500+ years to decompose. Carry a reusable bag.',
        icon: Icons.shopping_bag_outlined,
        color: Color(0xFFE65100),
      ),
      const _EcoTip(
        title: 'HAZARDOUS E-WASTE',
        description:
            'Batteries and paint should never go in regular trash. Take to collection hubs.',
        icon: Icons.bolt_outlined,
        color: Color(0xFFD84315),
      ),
      const _EcoTip(
        title: 'FLATTEN CARDBOARD',
        description:
            'Flatten boxes before recycling to save space in collection trucks.',
        icon: Icons.aspect_ratio_rounded,
        color: Color(0xFF8D6E63),
      ),
      const _EcoTip(
        title: 'COMPOST ORGANICS',
        description:
            'Compost fruit peels & vegetable scraps to create natural soil fertilizer.',
        icon: Icons.compost_rounded,
        color: Color(0xFF1B5E20),
      ),
      const _EcoTip(
        title: 'KNOW YOUR SCHEDULE',
        description:
            'Check your barangay collection schedule for specialized waste pickups.',
        icon: Icons.calendar_month_outlined,
        color: Color(0xFF00796B),
      ),
    ];

    final currentTip = tips[(DateTime.now().weekday - 1) % tips.length];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: currentTip.color.withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: currentTip.color.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  currentTip.color.withValues(alpha: 0.85),
                  currentTip.color,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: currentTip.color.withValues(alpha: 0.30),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(currentTip.icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'DAILY ECO-TIP',
                      style: GoogleFonts.manrope(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: currentTip.color,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: currentTip.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        _getDayName(),
                        style: GoogleFonts.manrope(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: currentTip.color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  currentTip.title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.onSurface,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  currentTip.description,
                  style: GoogleFonts.manrope(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getDayName() {
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return days[DateTime.now().weekday - 1];
  }
}

class _EcoTip {
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const _EcoTip({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
}
