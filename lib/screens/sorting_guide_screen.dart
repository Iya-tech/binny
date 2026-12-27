import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../widgets/binny_bottom_nav.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';
import '../services/history_service.dart';
import 'category_detail_screen.dart';

class SortingGuideScreen extends StatefulWidget {
  final bool hideBottomNav;

  const SortingGuideScreen({super.key, this.hideBottomNav = false});

  @override
  State<SortingGuideScreen> createState() => _SortingGuideScreenState();
}

class _SortingGuideScreenState extends State<SortingGuideScreen> {
  int _totalScans = 0;

  @override
  void initState() {
    super.initState();
    _loadTotalScans();
    HistoryService.changeNotifier.addListener(_loadTotalScans);
  }

  @override
  void dispose() {
    HistoryService.changeNotifier.removeListener(_loadTotalScans);
    super.dispose();
  }

  Future<void> _loadTotalScans() async {
    final history = await HistoryService.getHistory();
    if (mounted) setState(() => _totalScans = history.length);
  }

  // ── Category Data ──────────────────────────────────────────────────────────

  static const _categories = [
    _CategoryData(
      title: 'Biodegradable',
      description:
          'Organic waste that naturally decomposes over time. When disposed of correctly, it can be turned into compost that enriches the soil and reduces the need for chemical fertilizers.',
      icon: Icons.compost_rounded,
      color: Color(0xFF2E7D32),
      bgColor: Color(0xFFE8F5E9),
      gradientColors: [Color(0xFF1B5E20), Color(0xFF388E3C)],
      examples: [
        'Food Scraps',
        'Fruit Peels',
        'Vegetable Waste',
        'Leaves',
        'Paper',
        'Cardboard',
        'Eggshells',
        'Coffee Grounds',
      ],
      disposalSteps: [
        'Separate food waste from other trash at the source.',
        'Place in a designated green or compost bin.',
        'Avoid mixing with plastics or chemicals.',
        'If composting at home, layer with dry leaves or soil.',
        'Hand over to your LGU collection on scheduled days.',
      ],
      doThis:
          'Put in compost bins or organic waste bags. Support your barangay compost program.',
      avoidThis: 'Do not mix with plastics, metals, or hazardous items.',
      ra9003Reference:
          'Under RA 9003, biodegradable waste must be segregated at the source and collected separately by LGUs. Composting programs are encouraged to divert organic waste from landfills.',
    ),
    _CategoryData(
      title: 'Non-Biodegradable',
      description:
          'Synthetic materials that cannot be broken down naturally by the environment. These items persist in landfills for hundreds of years if not managed properly.',
      icon: Icons.delete_forever_rounded,
      color: Color(0xFFB71C1C),
      bgColor: Color(0xFFFFEBEE),
      gradientColors: [Color(0xFF7F0000), Color(0xFFE53935)],
      examples: [
        'Plastic Bags',
        'Styrofoam',
        'Synthetic Fabric',
        'Rubber',
        'Disposable Cups',
        'Sachets',
      ],
      disposalSteps: [
        'Segregate from biodegradable and recyclable waste.',
        'Place in the designated black or residual waste bin.',
        'Never burn — burning plastics releases toxic gases.',
        'Reduce use of single-use plastics whenever possible.',
        'Check if your LGU has a special collection for residual waste.',
      ],
      doThis:
          'Seal in a proper residual waste bag and place in the designated bin.',
      avoidThis:
          'Never burn or bury non-biodegradable waste. Do not throw in canals or waterways.',
      ra9003Reference:
          'RA 9003 prohibits open dumping and burning of non-biodegradable waste. LGUs are required to establish sanitary landfills as the final disposal site for residual waste.',
    ),
    _CategoryData(
      title: 'Recyclable',
      description:
          'Items that can be processed and transformed into new products, reducing the need for raw materials and lowering pollution. Proper segregation is the first step to recycling.',
      icon: Icons.recycling_rounded,
      color: Color(0xFF1565C0),
      bgColor: Color(0xFFE3F2FD),
      gradientColors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
      examples: [
        'Glass Bottles',
        'Aluminum Cans',
        'Cardboard',
        'PET Bottles',
        'Tin Cans',
        'Newspapers',
        'Clean Paper',
        'Metal Scraps',
      ],
      disposalSteps: [
        'Rinse containers to remove food residue before disposing.',
        'Flatten cardboard boxes to save space.',
        'Remove caps and labels from bottles if required by your LGU.',
        'Place in the designated blue or recycling bin.',
        'Bring to a junk shop or LGU recycling drop-off point.',
      ],
      doThis:
          'Clean items before disposal. Support local junk shops and recycling drives.',
      avoidThis:
          'Do not mix dirty or contaminated recyclables — it ruins the entire batch.',
      ra9003Reference:
          'RA 9003 mandates that LGUs set up material recovery facilities (MRFs) to collect, sort, and process recyclable materials. Citizens are encouraged to support local buy-back centers.',
    ),
    _CategoryData(
      title: 'Hazardous',
      description:
          'Dangerous materials that pose risks to human health and the environment. These items require special handling and must never be thrown in regular trash bins.',
      icon: Icons.warning_amber_rounded,
      color: Color(0xFFE65100),
      bgColor: Color(0xFFFFF3E0),
      gradientColors: [Color(0xFFBF360C), Color(0xFFFF6D00)],
      examples: [
        'Batteries',
        'E-Waste',
        'Paint',
        'Chemicals',
        'Medicines',
        'Fluorescent Bulbs',
        'Aerosol Cans',
        'Motor Oil',
      ],
      disposalSteps: [
        'Never mix hazardous waste with regular household trash.',
        'Store in original sealed containers until disposal.',
        'Bring to your LGU or barangay\'s hazardous waste collection event.',
        'For e-waste, return to the brand\'s authorized take-back program.',
        'Expired medicines should be returned to pharmacies or health centers.',
      ],
      doThis:
          'Use designated hazardous waste collection points. Store safely until drop-off.',
      avoidThis:
          'Never pour chemicals down drains, burn them, or throw batteries in regular bins.',
      ra9003Reference:
          'RA 9003, in relation to RA 6969 (Toxic Substances and Hazardous Waste Act), requires hazardous waste to be transported and disposed of by licensed waste haulers. Improper disposal is punishable by law.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Scrollable content — padding clears both top bar and bottom nav
          SafeArea(
            top: false,
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                20,
                56 + topPadding + 20,
                20,
                104 + bottomPadding + 20,
              ),
              child: BinnyResponsiveBody(
                maxWidth: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildGuideHeader(),
                    const SizedBox(height: 20),
                    ..._categories.map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildCategoryCard(context, cat),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildRA9003Banner(context),
                  ],
                ),
              ),
            ),
          ),

          // Top bar — hides back button when displayed as a bottom-nav tab
          BinnyTopBar(
            titleText: 'Sorting Guide',
            forceHideBackButton: widget.hideBottomNav,
          ),

          // Bottom nav
          if (!widget.hideBottomNav) const BinnyBottomNav(activeIndex: 3),
        ],
      ),
    );
  }

  Widget _buildGuideHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.secondaryContainer.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.eco_rounded, size: 13, color: Color(0xFF307231)),
              const SizedBox(width: 6),
              Text(
                '$_totalScans item${_totalScans == 1 ? '' : 's'} scanned so far',
                style: GoogleFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF307231),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Waste Disposal',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.0,
            height: 1.1,
            color: AppTheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tap any category to learn the correct way to dispose of it.',
          style: GoogleFonts.manrope(
            fontSize: 14,
            color: AppTheme.onSurfaceVariant,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard(BuildContext context, _CategoryData cat) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: cat.gradientColors[0].withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () {
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    CategoryDetailScreen(
                      title: cat.title,
                      description: cat.description,
                      color: cat.color,
                      icon: cat.icon,
                      examples: cat.examples,
                      disposalSteps: cat.disposalSteps,
                      doThis: cat.doThis,
                      avoidThis: cat.avoidThis,
                      ra9003Reference: cat.ra9003Reference,
                    ),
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
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                // Gradient Icon Badge
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: cat.gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: cat.gradientColors[0].withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(cat.icon, color: Colors.white, size: 28),
                ),

                const SizedBox(width: 16),

                // Title + Description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.onSurface,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cat.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          height: 1.5,
                          color: AppTheme.onSurfaceVariant.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Example tags — first 3 only
                      _buildExamplePreview(cat),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Arrow
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: cat.color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: cat.color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExamplePreview(_CategoryData cat) {
    final preview = cat.examples.take(3).toList();
    final extra = cat.examples.length - preview.length;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        ...preview.map(
          (e) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: cat.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              e,
              style: GoogleFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: cat.color,
              ),
            ),
          ),
        ),
        if (extra > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '+$extra more',
              style: GoogleFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRA9003Banner(BuildContext context) {
    return Container(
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () => Navigator.pushNamed(context, '/about'),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.30),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.gavel_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Learn RA 9003',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Philippine Ecological Solid Waste Management Act',
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.80),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Internal data model ─────────────────────────────────────────────────────

class _CategoryData {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final List<Color> gradientColors;
  final List<String> examples;
  final List<String> disposalSteps;
  final String doThis;
  final String avoidThis;
  final String ra9003Reference;

  const _CategoryData({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.gradientColors,
    required this.examples,
    required this.disposalSteps,
    required this.doThis,
    required this.avoidThis,
    required this.ra9003Reference,
  });
}
