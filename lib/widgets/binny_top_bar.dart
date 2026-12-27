import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class BinnyTopBar extends StatelessWidget {
  final Widget? title;
  final String? titleText;
  final bool showLogo;
  final List<Widget>? actions;
  final Widget? leading;
  final Color? logoColor;
  final bool showBorder;
  final bool forceHideBackButton;

  const BinnyTopBar({
    super.key,
    this.title,
    this.titleText,
    this.showLogo = false,
    this.actions,
    this.leading,
    this.logoColor,
    this.showBorder = false,
    this.forceHideBackButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final colorTheme = logoColor ?? AppTheme.primary;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 56 + topPadding,
            padding: EdgeInsets.only(top: topPadding, left: 8, right: 8),
            decoration: BoxDecoration(
              color: AppTheme.surface.withValues(alpha: 0.90),
              border: Border(
                bottom: BorderSide(
                  color: AppTheme.outlineVariant.withValues(
                    alpha: showBorder ? 0.25 : 0.10,
                  ),
                  width: 1,
                ),
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Row(
                  children: [
                    // Leading navigation action
                    if (leading != null)
                      leading!
                    else if (Navigator.of(context).canPop() &&
                        !forceHideBackButton)
                      _buildBackButton(context, colorTheme)
                    else
                      const SizedBox(width: 8),

                    // Center/Left title area
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            if (showLogo) ...[
                              _buildLogo(colorTheme),
                              const SizedBox(width: 10),
                              Text(
                                'Binny',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: colorTheme,
                                  letterSpacing: -1.2,
                                  height: 1.0,
                                ),
                              ),
                            ] else if (title != null)
                              Expanded(child: title!)
                            else if (titleText != null)
                              Flexible(
                                child: Text(
                                  titleText!,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: colorTheme,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // Right-aligned actions row
                    if (actions != null) ...actions!,

                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context, Color colorTheme) {
    return Tooltip(
      message: 'Back',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (Navigator.of(context).canPop()) {
              Navigator.pop(context);
            }
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              color: colorTheme.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.arrow_back_rounded, color: colorTheme, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo(Color colorTheme) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: logoColor != null
            ? LinearGradient(
                colors: [logoColor!, logoColor!.withValues(alpha: 0.75)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : AppTheme.leafGradient,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: (logoColor ?? AppTheme.primary).withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Center(
        child: Icon(Icons.eco_rounded, color: Colors.white, size: 18),
      ),
    );
  }
}
