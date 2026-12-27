import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import '../widgets/binny_bottom_nav.dart';
import '../widgets/binny_top_bar.dart';
import '../widgets/responsive_layout.dart';
import '../models/scan_result.dart';
import '../services/history_service.dart';
import 'scan_result_screen.dart';

class HistoryScreen extends StatefulWidget {
  final bool hideBottomNav;
  final ValueChanged<int>? onSwitchTab;
  final Future<void> Function()? onOpenScanner;
  final ValueNotifier<String?>? categoryFilterNotifier;

  const HistoryScreen({
    super.key,
    this.hideBottomNav = false,
    this.onSwitchTab,
    this.onOpenScanner,
    this.categoryFilterNotifier,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryItem> _history = [];
  bool _isLoading = true;

  // Search and filter states
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _searchQuery = "";
  String _selectedCategory = "ALL";

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchController.addListener(_onSearchChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
    HistoryService.changeNotifier.addListener(_onHistoryChanged);
    widget.categoryFilterNotifier?.addListener(_onExternalFilterChanged);
    _applyPendingExternalFilter();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryFilterNotifier != widget.categoryFilterNotifier) {
      oldWidget.categoryFilterNotifier?.removeListener(
        _onExternalFilterChanged,
      );
      widget.categoryFilterNotifier?.addListener(_onExternalFilterChanged);
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchFocus.removeListener(_onSearchFocusChanged);
    HistoryService.changeNotifier.removeListener(_onHistoryChanged);
    widget.categoryFilterNotifier?.removeListener(_onExternalFilterChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onHistoryChanged() {
    _loadHistory();
  }

  void _onExternalFilterChanged() {
    _applyPendingExternalFilter();
  }

  void _applyPendingExternalFilter() {
    final pending = widget.categoryFilterNotifier?.value;
    if (pending != null && pending.isNotEmpty) {
      if (mounted) {
        setState(() {
          _selectedCategory = pending.toUpperCase();
        });
      }
      widget.categoryFilterNotifier?.value = null;
    }
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  Future<void> _loadHistory() async {
    final items = await HistoryService.getHistory();
    if (mounted) {
      setState(() {
        _history = items;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    final List<HistoryItem> filteredItems = _history.where((item) {
      final matchesSearch =
          item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCategory =
          _selectedCategory == "ALL" ||
          AppTheme.normalizeCategory(item.category) ==
              _selectedCategory.toUpperCase();
      return matchesSearch && matchesCategory;
    }).toList();

    final bool hasScrollableCards =
        !_isLoading && _history.isNotEmpty && filteredItems.isNotEmpty;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Scrollable Timeline Content (lazy SliverList.builder for smooth scrolling)
          SafeArea(
            top: false,
            child: RefreshIndicator(
              color: AppTheme.primary,
              backgroundColor: Colors.white,
              edgeOffset: 56 + topPadding,
              onRefresh: _loadHistory,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      56 + topPadding + 20,
                      20,
                      24,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: BinnyResponsiveBody(
                        maxWidth: 560,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header
                            _buildImpactSummary(),
                            const SizedBox(height: 20),

                            // Search Bar
                            _buildSearchBar(),
                            const SizedBox(height: 14),

                            // Category Filter Chips
                            _buildCategoryFilters(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (hasScrollableCards)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.builder(
                        itemCount: filteredItems.length,
                        itemBuilder: (context, index) => BinnyResponsiveBody(
                          maxWidth: 560,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _buildHistoryItemCard(
                              context,
                              filteredItems[index],
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverToBoxAdapter(
                        child: BinnyResponsiveBody(
                          maxWidth: 560,
                          child: _buildHistoryStatePlaceholder(context),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      hasScrollableCards ? 8 : 24,
                      20,
                      104 + bottomPadding + 20,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: BinnyResponsiveBody(
                        maxWidth: 560,
                        child: _buildInsightBanner(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Universal Floating Top Bar
          BinnyTopBar(
            titleText: 'Scan History',
            forceHideBackButton: widget.hideBottomNav,
            actions: [
              if (_history.isNotEmpty)
                Tooltip(
                  message: 'Clear all history',
                  child: Material(
                    color: AppTheme.errorContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => _showClearAllConfirmationDialog(context),
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          Icons.delete_sweep_rounded,
                          color: AppTheme.error,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // Shared Floating Navigation
          if (!widget.hideBottomNav)
            BinnyBottomNav(activeIndex: 2, onReturn: _loadHistory),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final isFocused = _searchFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isFocused
              ? AppTheme.primary
              : AppTheme.outlineVariant.withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: isFocused ? 0.12 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        style: GoogleFonts.manrope(
          color: AppTheme.onSurface,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: 'Search your scan logs...',
          hintStyle: GoogleFonts.manrope(
            color: AppTheme.onSurfaceVariant.withValues(alpha: 0.45),
            fontSize: 14,
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(10),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppTheme.leafGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.search_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.onSurfaceVariant,
                      size: 14,
                    ),
                  ),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 4,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters() {
    final categories = [
      'ALL',
      'BIODEGRADABLE',
      'RECYCLABLE',
      'NON-BIODEGRADABLE',
      'HAZARDOUS',
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: categories.map((category) {
          final isSelected = _selectedCategory == category;
          final Color activeBg = category == 'ALL'
              ? AppTheme.primary
              : AppTheme.getCategoryColor(category);
          const Color activeText = Colors.white;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () {
                  setState(() {
                    _selectedCategory = category;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? activeBg : Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: activeBg.withValues(alpha: 0.30),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Text(
                    _shortCategoryLabel(category),
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isSelected
                          ? activeText
                          : AppTheme.onSurfaceVariant,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _shortCategoryLabel(String cat) {
    if (cat == 'NON-BIODEGRADABLE') return 'Non-Biodegradable';
    if (cat == 'BIODEGRADABLE') return 'Biodegradable';
    if (cat == 'RECYCLABLE') return 'Recyclable';
    if (cat == 'HAZARDOUS') return 'Hazardous';
    if (cat == 'ALL') return 'All';
    return cat;
  }

  Widget _buildImpactSummary() {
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
                'BINNY TRACKER',
                style: GoogleFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: const Color(0xFF307231),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          text: TextSpan(
            style: GoogleFonts.plusJakartaSans(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: AppTheme.onSurface,
              height: 1.1,
              letterSpacing: -1.0,
            ),
            children: [
              const TextSpan(text: 'Scans '),
              TextSpan(
                text: 'Logged.',
                style: GoogleFonts.plusJakartaSans(
                  fontStyle: FontStyle.italic,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _buildStatChip(
              '${_history.length} Total',
              AppTheme.primary,
              Colors.white,
            ),
            if (_history.isNotEmpty) ...[
              const SizedBox(width: 8),
              _buildStatChip(
                '${_history.where((i) => AppTheme.normalizeCategory(i.category) == 'RECYCLABLE').length} Recyclable',
                const Color(0xFF1565C0),
                Colors.white,
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildStatChip(String label, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: bgColor.withValues(alpha: 0.30),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        label,
        style: GoogleFonts.manrope(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildHistoryStatePlaceholder(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    if (_history.isEmpty) {
      return _buildEmptyState(
        icon: Icons.history_rounded,
        title: 'No scans yet',
        subtitle: 'Scan a waste item to see your logs and eco-points here.',
        actionLabel: 'Start Scanning',
        onAction: () async {
          if (widget.onOpenScanner != null) {
            await widget.onOpenScanner!();
          } else {
            await Navigator.pushNamed(context, '/scanner');
          }
          _loadHistory();
        },
      );
    }

    return _buildEmptyState(
      icon: Icons.search_off_rounded,
      title: 'No results found',
      subtitle: 'Try a different search term or clear your active filters.',
      actionLabel: 'Reset Filters',
      onAction: () {
        _searchController.clear();
        setState(() {
          _selectedCategory = "ALL";
          _searchQuery = "";
        });
      },
    );
  }

  Widget _buildHistoryItemCard(BuildContext context, HistoryItem item) {
    const monthNames = [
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
    final int h = item.timestamp.hour;
    final int hour12 = h % 12 == 0 ? 12 : h % 12;
    final String amPm = h < 12 ? 'AM' : 'PM';
    final timeStr =
        "${hour12.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')} $amPm";
    final dateStr =
        "${monthNames[item.timestamp.month - 1]} ${item.timestamp.day}, ${item.timestamp.year} • $timeStr";

    final icon = AppTheme.getCategoryIcon(item.category);
    return _buildHistoryCard(context, item, dateStr, icon);
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppTheme.secondaryContainer.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: AppTheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: GoogleFonts.manrope(
              fontSize: 14,
              color: AppTheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel,
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    HistoryItem item,
    String time,
    IconData bgIcon,
  ) {
    final Color categoryColor = Colors.white;
    final Color categoryBg = AppTheme.getCategoryColor(item.category);
    final List<Color> gradientColors = AppTheme.getCategoryGradientColors(
      item.category,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: categoryBg.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            final result = ScanResult(
              name: item.name,
              category: item.category,
              description: item.description,
              icon: bgIcon,
              categoryColor: categoryBg,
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
                    item.imagePath.isEmpty ? 'placeholder' : item.imagePath,
                  ),
                  fromHistory: true,
                  historyItem: item,
                ),
              ),
            ).then((_) => _loadHistory());
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Image with colored accent border
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [
                        gradientColors[0].withValues(alpha: 0.15),
                        gradientColors[1].withValues(alpha: 0.05),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: _buildCardImage(item.imagePath, gradientColors),
                  ),
                ),
                const SizedBox(width: 14),

                // Info section
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _buildCategoryBadge(
                                item.category,
                                categoryColor,
                                categoryBg,
                                bgIcon,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Tooltip(
                            message: 'Delete scan',
                            child: Material(
                              color: AppTheme.errorContainer.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                onTap: () => _showDeleteConfirmationDialog(
                                  context,
                                  item.id,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                child: const SizedBox(
                                  width: 32,
                                  height: 32,
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppTheme.error,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.onSurface,
                        ),
                      ),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          color: AppTheme.onSurfaceVariant.withValues(
                            alpha: 0.75,
                          ),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: AppTheme.onSurfaceVariant.withValues(
                              alpha: 0.72,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              time,
                              style: GoogleFonts.manrope(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.onSurfaceVariant.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardImage(String pathOrUrl, List<Color> gradientColors) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: pathOrUrl.isEmpty
          ? Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    gradientColors[0].withValues(alpha: 0.10),
                    gradientColors[1].withValues(alpha: 0.05),
                  ],
                ),
              ),
              child: Icon(
                Icons.image_not_supported_outlined,
                color: gradientColors[0].withValues(alpha: 0.40),
                size: 28,
              ),
            )
          : (kIsWeb ||
                pathOrUrl.startsWith('http') ||
                pathOrUrl.startsWith('blob:'))
          ? Image.network(
              pathOrUrl,
              width: 76,
              height: 76,
              fit: BoxFit.cover,
              errorBuilder: (context_, exception_, stackTrace_) => Container(
                width: 76,
                height: 76,
                color: AppTheme.surfaceContainerLow,
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            )
          : Image.file(
              File(pathOrUrl),
              width: 76,
              height: 76,
              fit: BoxFit.cover,
              errorBuilder: (context_, exception_, stackTrace_) => Container(
                width: 76,
                height: 76,
                color: AppTheme.surfaceContainerLow,
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ),
    );
  }

  Widget _buildCategoryBadge(
    String label,
    Color color,
    Color bg,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label.toUpperCase(),
              style: GoogleFonts.manrope(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.7,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightBanner() {
    final int total = _history.length;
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
            right: -16,
            bottom: -24,
            child: Icon(
              Icons.forest_rounded,
              size: 140,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                total == 0
                    ? 'Start Your Journey!'
                    : total == 1
                    ? 'Great First Step!'
                    : 'Keep It Up!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                total == 0
                    ? 'Scan your first waste item to begin sorting responsibly with Binny.'
                    : 'You\'ve classified $total item${total == 1 ? '' : 's'} so far. Every scan helps build a cleaner Philippines.',
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.85),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (widget.onSwitchTab != null) {
                      widget.onSwitchTab!(3);
                    } else {
                      Navigator.pushNamed(context, '/guide');
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View Sorting Guide',
                          style: GoogleFonts.manrope(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: AppTheme.primary,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog(BuildContext context, String id) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 48,
                    offset: const Offset(0, 24),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.errorContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.error,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Delete Record?',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This scan will be permanently deleted and cannot be recovered.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      color: AppTheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await HistoryService.deleteHistoryItem(id);
                        _loadHistory();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Yes, Delete',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.onSurfaceVariant,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showClearAllConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 48,
                    offset: const Offset(0, 24),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.errorContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.delete_sweep_rounded,
                      color: AppTheme.error,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Clear All History?',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All ${_history.length} scan records will be permanently removed from this device.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      color: AppTheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await HistoryService.clearHistory();
                        _loadHistory();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Yes, Clear All',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.onSurfaceVariant,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
