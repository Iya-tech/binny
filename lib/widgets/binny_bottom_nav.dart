import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class BinnyBottomNav extends StatelessWidget {
  final int activeIndex;
  final VoidCallback? onReturn;
  final ValueChanged<int>? onTap;

  const BinnyBottomNav({
    super.key,
    required this.activeIndex,
    this.onReturn,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Hide when keyboard is open to prevent overlap/squishing
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 100;
    if (isKeyboardOpen) return const SizedBox.shrink();

    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          bottomInset > 0 ? bottomInset + 10 : 22,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.94),
                      Colors.white.withValues(alpha: 0.90),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.7),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0D631B).withValues(alpha: 0.12),
                      blurRadius: 36,
                      spreadRadius: 0,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildNavItem(
                              context,
                              icon: Icons.home_rounded,
                              label: 'Home',
                              isActive: activeIndex == 0,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                if (onTap != null) {
                                  onTap!(0);
                                } else if (activeIndex != 0) {
                                  Navigator.pushNamedAndRemoveUntil(
                                    context,
                                    '/home',
                                    (route) => false,
                                  );
                                }
                              },
                            ),
                            _buildNavItem(
                              context,
                              icon: Icons.document_scanner_rounded,
                              label: 'Scan',
                              isActive: activeIndex == 1,
                              onTap: () async {
                                HapticFeedback.lightImpact();
                                if (onTap != null) {
                                  onTap!(1);
                                } else if (activeIndex != 1) {
                                  await Navigator.pushNamed(
                                    context,
                                    '/scanner',
                                  );
                                  if (onReturn != null) {
                                    onReturn!();
                                  }
                                }
                              },
                            ),
                            _buildNavItem(
                              context,
                              icon: Icons.history_rounded,
                              label: 'History',
                              isActive: activeIndex == 2,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                if (onTap != null) {
                                  onTap!(2);
                                } else if (activeIndex != 2) {
                                  Navigator.pushNamedAndRemoveUntil(
                                    context,
                                    '/history',
                                    (route) => false,
                                  );
                                }
                              },
                            ),
                            _buildNavItem(
                              context,
                              icon: Icons.lightbulb_rounded,
                              label: 'Guide',
                              isActive: activeIndex == 3,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                if (onTap != null) {
                                  onTap!(3);
                                } else if (activeIndex != 3) {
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
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: label,
      button: true,
      selected: isActive,
      child: Tooltip(
        message: label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isActive ? 16 : 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                gradient: isActive ? AppTheme.leafGradient : null,
                borderRadius: BorderRadius.circular(28),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.30),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    color: isActive ? Colors.white : const Color(0xFF5D6E59),
                    size: 21,
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: GoogleFonts.manrope(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
