import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class PrivacyUtils {
  /// Opens the in-app Legal Sheet showing both Privacy Policy and Terms of Service.
  /// Pass [initialTab] = 0 for Privacy Policy or 1 for Terms of Service.
  static void showFullPolicy(BuildContext context, {int initialTab = 0}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (sheetContext) => _LegalBottomSheet(initialTab: initialTab),
    );
  }

  static void showTermsOfService(BuildContext context) {
    showFullPolicy(context, initialTab: 1);
  }
}

class _LegalBottomSheet extends StatefulWidget {
  final int initialTab;

  const _LegalBottomSheet({required this.initialTab});

  @override
  State<_LegalBottomSheet> createState() => _LegalBottomSheetState();
}

class _LegalBottomSheetState extends State<_LegalBottomSheet> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(32),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                24,
                14,
                24,
                bottomInset > 0 ? bottomInset + 16 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppTheme.onSurfaceVariant.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header with explicit Close button
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: AppTheme.leafGradient,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(
                          _selectedTab == 0
                              ? Icons.policy_outlined
                              : Icons.gavel_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedTab == 0
                              ? 'Privacy Policy'
                              : 'Terms of Service',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: AppTheme.onSurface,
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Close',
                        child: Material(
                          color: AppTheme.surfaceContainerHigh,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.pop(context),
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(
                                Icons.close_rounded,
                                color: AppTheme.onSurfaceVariant,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Segmented toggle between Privacy Policy & Terms of Service
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceContainerHigh.withValues(
                        alpha: 0.7,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _buildTabButton(label: 'Privacy Policy', index: 0),
                        _buildTabButton(label: 'Terms of Service', index: 1),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Scrollable content
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: _selectedTab == 0
                          ? _buildPrivacyContent()
                          : _buildTermsContent(),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Explicit footer Close / Got It CTA
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Got It',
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
      ),
    );
  }

  Widget _buildTabButton({required String label, required int index}) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _selectedTab = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: Text(
                label,
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrivacyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSection(
          icon: Icons.camera_alt_outlined,
          iconBg: const Color(0xFFE3F2FD),
          iconColor: const Color(0xFF1565C0),
          title: '1. Camera & AI Analysis',
          body:
              'Binny accesses your camera or selected gallery photos only when you start a scan. Photos are sent securely to Google Gemini solely to identify the waste category and provide disposal guidance.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.cloud_done_outlined,
          iconBg: const Color(0xFFE8F5E9),
          iconColor: const Color(0xFF2E7D32),
          title: '2. Private Scan History',
          body:
              'Your scan history and eco-progress are scoped to your account so only you can view your activity and badges.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.lock_outline,
          iconBg: const Color(0xFFFFF8E1),
          iconColor: const Color(0xFFF57F17),
          title: '3. Data Protection',
          body:
              'Your account credentials and profile data are protected with Firebase Authentication and encrypted connections.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.shield_outlined,
          iconBg: const Color(0xFFF3E5F5),
          iconColor: const Color(0xFF6A1B9A),
          title: '4. Your Control',
          body:
              'You can delete individual scan records, clear your history, or permanently delete your account and stored data at any time from Profile Settings.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.block_outlined,
          iconBg: const Color(0xFFFFEBEE),
          iconColor: const Color(0xFFB71C1C),
          title: '5. What We Never Do',
          body:
              'We do not sell your personal information, track your GPS location, or access files outside the photos you explicitly choose to scan.',
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildTermsContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSection(
          icon: Icons.eco_outlined,
          iconBg: const Color(0xFFE8F5E9),
          iconColor: const Color(0xFF2E7D32),
          title: '1. Purpose of Binny',
          body:
              'Binny is an educational and household waste-sorting assistant designed to support proper segregation under Republic Act No. 9003 in the Philippines.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.auto_awesome_outlined,
          iconBg: const Color(0xFFE3F2FD),
          iconColor: const Color(0xFF1565C0),
          title: '2. AI Guidance Disclaimer',
          body:
              'AI classifications are intended as helpful guidance. Always follow your local barangay or LGU waste collection rules, especially for hazardous materials.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.person_outline_rounded,
          iconBg: const Color(0xFFFFF8E1),
          iconColor: const Color(0xFFF57F17),
          title: '3. Responsible Use',
          body:
              'Keep your account credentials secure and only upload clear photos of physical waste items for classification.',
        ),
        const SizedBox(height: 12),
        _buildSection(
          icon: Icons.delete_outline_rounded,
          iconBg: const Color(0xFFFFEBEE),
          iconColor: const Color(0xFFB71C1C),
          title: '4. Account Removal',
          body:
              'You may stop using Binny and delete your account at any time in Profile Settings. Account deletion permanently removes your profile, history, and uploaded scans.',
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildSection({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.outlineVariant.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF40493D).withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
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
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.onSurface,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  body,
                  style: GoogleFonts.manrope(
                    fontSize: 13,
                    color: AppTheme.onSurfaceVariant,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
