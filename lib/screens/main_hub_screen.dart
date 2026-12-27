import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/binny_bottom_nav.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'sorting_guide_screen.dart';

class MainHubScreen extends StatefulWidget {
  final int initialIndex;

  const MainHubScreen({super.key, this.initialIndex = 0});

  @override
  State<MainHubScreen> createState() => _MainHubScreenState();
}

class _MainHubScreenState extends State<MainHubScreen> {
  late int _currentIndex;
  final ValueNotifier<String?> _historyCategoryFilter = ValueNotifier<String?>(
    null,
  );

  @override
  void initState() {
    super.initState();
    // index 0 -> Home, index 2 -> History, index 3 -> Guide
    _currentIndex = widget.initialIndex;
  }

  @override
  void didUpdateWidget(covariant MainHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      setState(() {
        _currentIndex = widget.initialIndex;
      });
    }
  }

  @override
  void dispose() {
    _historyCategoryFilter.dispose();
    super.dispose();
  }

  void _switchTab(int index, {String? historyCategory}) {
    if (historyCategory != null) {
      _historyCategoryFilter.value = historyCategory;
    }
    if (mounted) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  Future<void> _openScanner() async {
    final prefs = await SharedPreferences.getInstance();
    final hasConsented = prefs.getBool('hasConsentedToPrivacy') ?? false;
    if (!mounted) return;

    if (hasConsented) {
      await Navigator.pushNamed(context, '/scanner');
    } else {
      await Navigator.pushNamed(context, '/privacy');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F5), // mint-white surface
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: [
              HomeScreen(
                hideBottomNav: true,
                onSwitchTab: _switchTab,
                onOpenScanner: _openScanner,
              ),
              // Placement placeholder for Index 1 (Scan Tab is pushed)
              const SizedBox.shrink(),
              HistoryScreen(
                hideBottomNav: true,
                onSwitchTab: (index) => _switchTab(index),
                onOpenScanner: _openScanner,
                categoryFilterNotifier: _historyCategoryFilter,
              ),
              const SortingGuideScreen(hideBottomNav: true),
            ],
          ),

          BinnyBottomNav(
            activeIndex: _currentIndex,
            onTap: (index) async {
              if (index == 1) {
                await _openScanner();
              } else {
                _switchTab(index);
              }
            },
          ),
        ],
      ),
    );
  }
}
