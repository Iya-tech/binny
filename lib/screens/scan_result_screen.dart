import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/app_theme.dart';
import '../models/scan_result.dart';
import '../widgets/binny_bottom_nav.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';
import '../utils/image_utils.dart';
import '../services/history_service.dart';
import '../services/gamification_service.dart';
import 'disposal_tips_screen.dart';

class ScanResultScreen extends StatefulWidget {
  final ScanResult result;
  final XFile photo;
  final bool fromHistory;
  final HistoryItem? historyItem;

  const ScanResultScreen({
    super.key,
    required this.result,
    required this.photo,
    this.fromHistory = false,
    this.historyItem,
  });

  @override
  State<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends State<ScanResultScreen> {
  bool _feedbackSubmitted = false;
  bool _isSubmittingFeedback = false;
  int _pointsAwarded = 0;
  double _streakMultiplier = 1.0;

  @override
  void initState() {
    super.initState();
    _pointsAwarded = GamificationService.getPointsForCategory(
      widget.result.category,
    );
    _loadPointsInfo();
    // Only evaluate badge unlocks for fresh scans (not history items)
    if (!widget.fromHistory) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForBadgeUnlocks();
      });
    }
  }

  Future<void> _loadPointsInfo() async {
    if (widget.historyItem != null) {
      try {
        final info = await GamificationService.getPointsInfoForItem(
          widget.historyItem!,
        );
        if (mounted) {
          setState(() {
            _pointsAwarded = info.points;
            _streakMultiplier = info.multiplier;
          });
        }
      } catch (e) {
        debugPrint("Error loading points info: $e");
      }
    }
  }

  Future<void> _checkForBadgeUnlocks() async {
    try {
      final history = await HistoryService.getHistory();
      if (history.isEmpty) return;

      // Extract new history (which includes current scan)
      final newHistory = history;
      // Reconstruct old history by excluding this exact scan item
      final oldHistory = widget.historyItem != null
          ? history.where((e) => e.id != widget.historyItem!.id).toList()
          : history.sublist(1);

      final newlyUnlocked = await GamificationService.checkNewBadgeUnlocks(
        oldHistory,
        newHistory,
      );

      if (newlyUnlocked.isNotEmpty && mounted) {
        for (final badge in newlyUnlocked) {
          if (!mounted) break;
          await _showBadgeUnlockCelebration(badge);
        }
      }
    } catch (e) {
      debugPrint("Error checking badge unlocks: $e");
    }
  }

  Future<void> _showBadgeUnlockCelebration(BadgeItem badge) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (dialogContext) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: badge.color.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: badge.color.withValues(alpha: 0.15),
                      blurRadius: 36,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header tag
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFACF4A4).withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'NEW ACHIEVEMENT',
                        style: GoogleFonts.manrope(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          color: const Color(0xFF005312),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Glowing Badge Emblem with Custom colors
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badge.color.withValues(alpha: 0.08),
                          ),
                        ),
                        Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badge.color.withValues(alpha: 0.18),
                          ),
                        ),
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                badge.color.withValues(alpha: 0.8),
                                badge.color,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: badge.color.withValues(alpha: 0.45),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              badge.icon,
                              color: Colors.white,
                              size: 38,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Badge Name
                    Text(
                      badge.name,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Milestone criteria description
                    Text(
                      badge.description,
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        height: 1.6,
                        color: AppTheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),

                    // Action Button
                    Container(
                      width: double.infinity,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: AppTheme.leafGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primary.withValues(alpha: 0.25),
                            offset: const Offset(0, 8),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.pop(dialogContext),
                          child: Center(
                            child: Text(
                              'Claim Achievement',
                              style: GoogleFonts.manrope(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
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
        );
      },
    );
  }

  Future<void> _submitFeedback(bool isThumbsUp) async {
    if (_isSubmittingFeedback || _feedbackSubmitted) return;
    setState(() => _isSubmittingFeedback = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance.collection('feedbacks').add({
        'userId': user?.uid ?? 'anonymous',
        'isThumbsUp': isThumbsUp,
        'category': widget.result.category,
        'name': widget.result.name,
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        _feedbackSubmitted = true;
        _isSubmittingFeedback = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Thank you for your feedback!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: AppTheme.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    } catch (e) {
      debugPrint("Feedback error: $e");
      if (!mounted) return;
      setState(() => _isSubmittingFeedback = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Could not submit feedback right now. Please check your connection.',
            style: TextStyle(color: Colors.white),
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

  Future<void> _shareResult() async {
    final String text =
        'I just categorized a ${widget.result.name} as ${widget.result.category} using the #BinnyApp! Sort your waste responsibly.';
    // On Web or when the image is a remote URL, share text only since local
    // dart:io file watermarking is only available on native mobile/desktop.
    final bool isNetworkOrWeb =
        kIsWeb ||
        widget.photo.path.startsWith('http') ||
        widget.photo.path.startsWith('blob:') ||
        widget.photo.path.isEmpty ||
        widget.photo.path == 'placeholder';
    final bool hasLocalFile =
        !isNetworkOrWeb && await File(widget.photo.path).exists();
    if (!hasLocalFile) {
      await SharePlus.instance.share(ShareParams(text: text));
    } else {
      BuildContext? loadingDialogContext;
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dCtx) {
            loadingDialogContext = dCtx;
            return const PopScope(
              canPop: false,
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              ),
            );
          },
        );
      }

      void closeLoadingDialog() {
        final dCtx = loadingDialogContext;
        if (dCtx != null && dCtx.mounted) {
          loadingDialogContext = null;
          Navigator.of(dCtx).pop();
        }
      }

      try {
        final watermarkedPath = await ImageUtils.addBinnyWatermark(
          originalPath: widget.photo.path,
          itemName: widget.result.name,
          category: widget.result.category,
        );

        closeLoadingDialog();

        if (watermarkedPath != null) {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(watermarkedPath)], text: text),
          );
        } else {
          await SharePlus.instance.share(
            ShareParams(files: [widget.photo], text: text),
          );
        }
      } catch (e) {
        debugPrint('Watermarked share failed, falling back to text share: $e');
        closeLoadingDialog();
        await SharePlus.instance.share(ShareParams(text: text));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Standard timestamp for the UI (12-hour AM/PM format)
    final scanTimestamp = widget.historyItem?.timestamp ?? DateTime.now();
    final int hour12 = scanTimestamp.hour % 12 == 0
        ? 12
        : scanTimestamp.hour % 12;
    final String amPm = scanTimestamp.hour < 12 ? 'AM' : 'PM';
    final String timeStr =
        "${hour12.toString().padLeft(2, '0')}:${scanTimestamp.minute.toString().padLeft(2, '0')} $amPm";
    final dateStr =
        "${_getMonthName(scanTimestamp.month)} ${scanTimestamp.day}";
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // ── Scrollable Content ──
          SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 56 + topPadding + 16, 24, 120),
              child: BinnyResponsiveBody(
                maxWidth: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroImage(context, dateStr, timeStr),

                    const SizedBox(height: 16),

                    // ── Classification Bento Card ──
                    _buildClassificationCard(),

                    const SizedBox(height: 16),

                    // ── Detail Grid (Date & Time) ──
                    _buildDetailGrid(dateStr, timeStr),

                    const SizedBox(height: 24),

                    // ── Action Buttons ──
                    _buildActionButtons(context),

                    const SizedBox(height: 24),

                    // ── Scan Feedback ──
                    _buildFeedbackSection(),

                    const SizedBox(height: 24),

                    // ── Pro Tip Card ──
                    _buildProTipCard(),
                  ],
                ),
              ),
            ),
          ),

          // ── Frosted Top Bar ──
          const BinnyTopBar(showLogo: true),

          // Shared Floating Navigation with explicit tab handling
          BinnyBottomNav(
            activeIndex: widget.fromHistory ? 2 : 1,
            onTap: (index) {
              if (index == 0) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/home',
                  (route) => false,
                );
              } else if (index == 1) {
                if (widget.fromHistory) {
                  Navigator.pushReplacementNamed(context, '/scanner');
                } else {
                  Navigator.pop(context);
                }
              } else if (index == 2) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/history',
                  (route) => false,
                );
              } else if (index == 3) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/guide',
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroImage(BuildContext context, String date, String time) {
    return Container(
      height: 280,
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The Captured Photo
          _buildScanImage(widget.photo.path),

          // High-contrast frosted Timestamp Overlay
          Positioned(
            top: 20,
            right: 20,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.52),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$date, $time',
                        style: GoogleFonts.manrope(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Viewfinder Frame Corners
          _buildViewfinderCorners(),
        ],
      ),
    );
  }

  Widget _buildScanImage(String path) {
    if (path.isEmpty || path == 'placeholder') {
      return Container(
        color: AppTheme.surfaceContainerLow,
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: AppTheme.onSurfaceVariant,
            size: 64,
          ),
        ),
      );
    }
    if (kIsWeb || path.startsWith('http') || path.startsWith('blob:')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (ctx, err, stack) => Container(
          color: AppTheme.surfaceContainerLow,
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppTheme.onSurfaceVariant,
              size: 64,
            ),
          ),
        ),
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (ctx, err, stack) => Container(
        color: AppTheme.surfaceContainerLow,
        child: const Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: AppTheme.onSurfaceVariant,
            size: 64,
          ),
        ),
      ),
    );
  }

  Widget _buildViewfinderCorners() {
    return Stack(
      children: [
        Positioned(
          top: 32,
          left: 32,
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppTheme.primary, width: 4),
                left: BorderSide(color: AppTheme.primary, width: 4),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 32,
          right: 32,
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppTheme.primary, width: 4),
                right: BorderSide(color: AppTheme.primary, width: 4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClassificationCard() {
    final Color catColor = widget.result.categoryColor;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: catColor.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: catColor,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: [
                    BoxShadow(
                      color: catColor.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.result.icon, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      widget.result.category.toUpperCase(),
                      style: GoogleFonts.manrope(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: AppTheme.primary,
                      size: 14,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '+$_pointsAwarded XP',
                      style: GoogleFonts.manrope(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_streakMultiplier > 1.0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFFFB74D),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.whatshot_rounded,
                        color: Color(0xFFE65100),
                        size: 14,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${_streakMultiplier}x Streak',
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFFE65100),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.result.name,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: AppTheme.onSurface,
              letterSpacing: -0.8,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.result.description,
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.onSurfaceVariant.withValues(alpha: 0.85),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailGrid(String date, String time) {
    return _buildInfoSmallCard(
      icon: Icons.calendar_today_rounded,
      label: 'SCANNED ON',
      value: '$date, $time',
    );
  }

  Widget _buildInfoSmallCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: AppTheme.primary, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.manrope(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        _buildActionButton(
          label: 'View Disposal Tips',
          icon: Icons.visibility_rounded,
          isPrimary: true,
          onPressed: () {
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    DisposalTipsScreen(result: widget.result),
                transitionsBuilder:
                    (context, animation, secondaryAnimation, child) {
                      const begin = Offset(0.0, 0.05);
                      const end = Offset.zero;
                      const curve = Curves.easeOutCubic;
                      var tween = Tween(
                        begin: begin,
                        end: end,
                      ).chain(CurveTween(curve: curve));
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: animation.drive(tween),
                          child: child,
                        ),
                      );
                    },
                transitionDuration: const Duration(milliseconds: 300),
                reverseTransitionDuration: const Duration(milliseconds: 250),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                label: 'Scan Another',
                icon: Icons.center_focus_strong_rounded,
                isPrimary: false,
                onPressed: () {
                  if (widget.fromHistory) {
                    Navigator.pushReplacementNamed(context, '/scanner');
                  } else {
                    Navigator.pop(context);
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionButton(
                label: 'Share Result',
                icon: Icons.share_rounded,
                isPrimary: false,
                onPressed: _shareResult,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required bool isPrimary,
    required VoidCallback onPressed,
  }) {
    return Container(
      height: 60,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isPrimary ? AppTheme.leafGradient : null,
        color: isPrimary ? null : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: isPrimary
            ? null
            : Border.all(
                color: AppTheme.outlineVariant.withValues(alpha: 0.25),
                width: 1.5,
              ),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.30),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: isPrimary ? Colors.white : AppTheme.primary,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isPrimary ? Colors.white : AppTheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackSection() {
    if (_feedbackSubmitted) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.secondaryContainer.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: AppTheme.primary),
            const SizedBox(width: 8),
            Text(
              'Thank you for your feedback!',
              style: GoogleFonts.manrope(
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Was this classification correct?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isSubmittingFeedback
                    ? null
                    : () => _submitFeedback(true),
                icon: const Icon(Icons.thumb_up_alt_outlined, size: 18),
                label: const Text(
                  'Yes, Correct',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 10,
                  ),
                  side: const BorderSide(color: AppTheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isSubmittingFeedback
                    ? null
                    : () => _submitFeedback(false),
                icon: const Icon(Icons.thumb_down_alt_outlined, size: 18),
                label: const Text(
                  'No, Incorrect',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 10,
                  ),
                  side: const BorderSide(color: AppTheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProTipCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFACF4A4).withValues(alpha: 0.50),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD54F), Color(0xFFF57F17)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF57F17).withValues(alpha: 0.30),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.lightbulb_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pro Tip',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.result.tip ??
                      'Removing the plastic label and cap can help processing centers recycle this item faster!',
                  style: GoogleFonts.manrope(
                    fontSize: 13,
                    color: AppTheme.onSurfaceVariant.withValues(alpha: 0.85),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }
}
