import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/gamification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  @override
  void initState() {
    super.initState();
    // Count reading the full RA 9003 overview toward the RA 9003 Scholar badge
    GamificationService.incrementRa9003ViewCount().catchError((_) => 0);
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 56 + topPadding + 20, 20, 40),
              child: BinnyResponsiveBody(
                maxWidth: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroBrand(),

                    const SizedBox(height: 28),

                    // ── Mission Statement ──
                    _buildSection(
                      icon: Icons.track_changes_rounded,
                      label: 'Our Mission',
                      child: Text(
                        'Binny empowers every Filipino household to segregate waste correctly through AI-powered scanning. By making proper waste disposal accessible and easy, we help communities comply with RA 9003 and move toward a cleaner, greener Philippines.',
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          height: 1.65,
                          color: AppTheme.onSurfaceVariant,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── RA 9003 Card ──
                    _buildRA9003Card(),

                    const SizedBox(height: 16),

                    // ── Required Waste Categories ──
                    _buildSection(
                      icon: Icons.category_rounded,
                      label: 'Required Waste Categories',
                      child: Column(
                        children: [
                          _buildCategoryRow(
                            icon: Icons.compost_rounded,
                            gradientColors: AppTheme.bioGradientColors,
                            title: 'Biodegradable',
                            description:
                                'Food scraps, yard waste, and organic matter that naturally decomposes.',
                          ),
                          const SizedBox(height: 12),
                          _buildCategoryRow(
                            icon: Icons.delete_forever_rounded,
                            gradientColors: AppTheme.nonBioGradientColors,
                            title: 'Non-Biodegradable',
                            description:
                                'Synthetic materials like plastic bags and styrofoam that persist indefinitely.',
                          ),
                          const SizedBox(height: 12),
                          _buildCategoryRow(
                            icon: Icons.recycling_rounded,
                            gradientColors: AppTheme.recyclableGradientColors,
                            title: 'Recyclable',
                            description:
                                'Glass, metal, paper, and plastic bottles that can be processed into new products.',
                          ),
                          const SizedBox(height: 12),
                          _buildCategoryRow(
                            icon: Icons.warning_amber_rounded,
                            gradientColors: AppTheme.hazardousGradientColors,
                            title: 'Hazardous',
                            description:
                                'Batteries, chemicals, and e-waste that require special handling and disposal.',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── How It Works ──
                    _buildSection(
                      icon: Icons.auto_awesome_rounded,
                      label: 'How Binny Works',
                      child: Column(
                        children: [
                          _buildHowItWorksStep(
                            number: '1',
                            title: 'Point & Scan',
                            description:
                                'Open the scanner and photograph any waste item using your camera.',
                          ),
                          const SizedBox(height: 14),
                          _buildHowItWorksStep(
                            number: '2',
                            title: 'AI Classification',
                            description:
                                'Gemini AI analyzes the image and identifies the waste category in seconds.',
                          ),
                          const SizedBox(height: 14),
                          _buildHowItWorksStep(
                            number: '3',
                            title: 'Dispose Correctly',
                            description:
                                'Follow the tailored disposal tips to place waste in the right bin.',
                          ),
                          const SizedBox(height: 14),
                          _buildHowItWorksStep(
                            number: '4',
                            title: 'Track Your Impact',
                            description:
                                'Build your eco score, unlock badges, and watch your contribution grow.',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── App Info Footer ──
                    _buildAppInfoCard(),
                  ],
                ),
              ),
            ),
          ),

          // ── Top Bar ──
          const BinnyTopBar(titleText: 'About Binny'),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildHeroBrand() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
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
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Opacity(
              opacity: 0.08,
              child: Icon(
                Icons.recycling_rounded,
                size: 160,
                color: Colors.white,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo badge
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Binny',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -2.0,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'AI Waste Segregation Assistant',
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildHeroBadge('Version 1.0.0'),
                  _buildHeroBadge('Philippines'),
                  _buildHeroBadge('RA 9003'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.manrope(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.90),
        ),
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required String label,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 17),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildRA9003Card() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.15),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: AppTheme.leafGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Republic Act No. 9003',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Ecological Solid Waste Management Act of 2000',
            style: GoogleFonts.manrope(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'A landmark Philippine environmental law that mandates proper solid waste management through reduction, segregation, collection, transport, processing, and disposal. It requires all households and establishments to segregate waste at the source into the four categories.',
            style: GoogleFonts.manrope(
              fontSize: 13,
              height: 1.65,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildLawChip(Icons.location_city_rounded, 'LGU-mandated'),
              _buildLawChip(Icons.balance_rounded, 'Penalizes violation'),
              _buildLawChip(Icons.forest_rounded, 'Since 2000'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLawChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryRow({
    required IconData icon,
    required List<Color> gradientColors,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: gradientColors[0].withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: GoogleFonts.manrope(
                  fontSize: 12,
                  height: 1.5,
                  color: AppTheme.onSurfaceVariant.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHowItWorksStep({
    required String number,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            gradient: AppTheme.leafGradient,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              number,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  height: 1.5,
                  color: AppTheme.onSurfaceVariant.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAppInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildInfoRow(Icons.info_outline_rounded, 'Version', '1.0.0'),
              _buildInfoRow(Icons.flag_rounded, 'Country', 'Philippines'),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFBFCABA), thickness: 0.5),
          const SizedBox(height: 16),
          Text(
            'Built with care for a cleaner Philippines.',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.onSurfaceVariant.withValues(alpha: 0.78),
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: AppTheme.onSurfaceVariant.withValues(alpha: 0.78),
        ),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppTheme.onSurfaceVariant.withValues(alpha: 0.78),
                letterSpacing: 0.5,
              ),
            ),
            Text(
              value,
              style: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
