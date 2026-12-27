import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'history_service.dart';

class BadgeItem {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final bool isUnlocked;
  final int currentProgress;
  final int targetProgress;
  final String criteria;

  BadgeItem({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.color,
    required this.isUnlocked,
    required this.currentProgress,
    required this.targetProgress,
    required this.criteria,
  });
}

class LevelInfo {
  final int currentLevel;
  final String rankName;
  final int pointsInCurrentLevel;
  final int pointsNeededForNextLevel;
  final double progressPercent;
  final int totalPoints;

  LevelInfo({
    required this.currentLevel,
    required this.rankName,
    required this.pointsInCurrentLevel,
    required this.pointsNeededForNextLevel,
    required this.progressPercent,
    required this.totalPoints,
  });
}

class ScanPointsInfo {
  final int points;
  final double multiplier;
  final int streakAtScan;

  ScanPointsInfo({
    required this.points,
    required this.multiplier,
    required this.streakAtScan,
  });
}

class GamificationService {
  static const String _ra9003Key = 'ra_9003_view_count';

  static String _resolveRa9003Key() {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        return '${_ra9003Key}_$uid';
      }
    } catch (_) {
      // Firebase may not be initialized in unit tests.
    }
    return _ra9003Key;
  }

  static int getPointsForCategory(String category) {
    switch (category.toUpperCase()) {
      case 'BIODEGRADABLE':
        return 10;
      case 'NON-BIODEGRADABLE':
        return 10;
      case 'RECYCLABLE':
        return 15;
      case 'HAZARDOUS':
        return 25;
      default:
        return 10;
    }
  }

  static double getStreakMultiplier(int streak) {
    if (streak >= 6) {
      return 1.5;
    } else if (streak >= 3) {
      return 1.2;
    } else {
      return 1.0;
    }
  }

  static int calculateCurrentStreak(List<HistoryItem> history) {
    if (history.isEmpty) return 0;

    final Set<DateTime> uniqueDates = history.map((item) {
      final t = item.timestamp.toLocal();
      return DateTime(t.year, t.month, t.day);
    }).toSet();

    final List<DateTime> sortedDates = uniqueDates.toList();
    sortedDates.sort((a, b) => a.compareTo(b));

    int runningStreak = 1;
    for (int i = 0; i < sortedDates.length - 1; i++) {
      final difference = sortedDates[i + 1].difference(sortedDates[i]).inDays;
      if (difference == 1) {
        runningStreak++;
      } else if (difference > 1) {
        runningStreak = 1;
      }
    }

    final now = DateTime.now().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final lastScanDate = sortedDates.last;
    final diffFromToday = today.difference(lastScanDate).inDays;

    if (diffFromToday > 1) {
      return 0;
    }

    return runningStreak;
  }

  static int calculateTotalPoints(List<HistoryItem> history) {
    if (history.isEmpty) return 0;

    final List<HistoryItem> sortedHistory = List.from(history);
    sortedHistory.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    int total = 0;
    int runningStreak = 0;
    DateTime? lastDate;

    for (var item in sortedHistory) {
      final t = item.timestamp.toLocal();
      final date = DateTime(t.year, t.month, t.day);

      if (lastDate == null) {
        runningStreak = 1;
      } else {
        final diff = date.difference(lastDate).inDays;
        if (diff == 1) {
          runningStreak++;
        } else if (diff > 1) {
          runningStreak = 1;
        }
      }
      lastDate = date;

      final multiplier = getStreakMultiplier(runningStreak);
      total += (getPointsForCategory(item.category) * multiplier).round();
    }

    return total;
  }

  static Future<ScanPointsInfo> getPointsInfoForItem(
    HistoryItem targetItem,
  ) async {
    final history = await HistoryService.getHistory();
    final List<HistoryItem> items = List.from(history);
    if (!items.any((e) => e.id == targetItem.id)) {
      items.add(targetItem);
    }

    items.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    int runningStreak = 0;
    DateTime? lastDate;

    int pointsForItem = getPointsForCategory(targetItem.category);
    double activeMultiplier = 1.0;
    int streakAtScan = 0;

    for (var item in items) {
      final t = item.timestamp.toLocal();
      final date = DateTime(t.year, t.month, t.day);

      if (lastDate == null) {
        runningStreak = 1;
      } else {
        final diff = date.difference(lastDate).inDays;
        if (diff == 1) {
          runningStreak++;
        } else if (diff > 1) {
          runningStreak = 1;
        }
      }
      lastDate = date;

      if (item.id == targetItem.id) {
        activeMultiplier = getStreakMultiplier(runningStreak);
        pointsForItem = (getPointsForCategory(item.category) * activeMultiplier)
            .round();
        streakAtScan = runningStreak;
        break;
      }
    }

    return ScanPointsInfo(
      points: pointsForItem,
      multiplier: activeMultiplier,
      streakAtScan: streakAtScan,
    );
  }

  static LevelInfo getLevelInfo(int points) {
    int level = 1;
    String rank = "Eco Novice";
    int currentLevelPoints = 0;
    int neededForNext = 100;
    double progress = 0.0;

    if (points < 100) {
      level = 1;
      rank = "Eco Novice";
      currentLevelPoints = points;
      neededForNext = 100;
      progress = points / 100.0;
    } else if (points < 300) {
      level = 2;
      rank = "Waste Warrior";
      currentLevelPoints = points - 100;
      neededForNext = 200;
      progress = currentLevelPoints / 200.0;
    } else if (points < 600) {
      level = 3;
      rank = "Green Ambassador";
      currentLevelPoints = points - 300;
      neededForNext = 300;
      progress = currentLevelPoints / 300.0;
    } else {
      level = 4;
      rank = "Eco Sentinel";
      currentLevelPoints = points - 600;
      neededForNext = 1000; // soft cap
      progress = (currentLevelPoints / 1000.0).clamp(0.0, 1.0);
    }

    return LevelInfo(
      currentLevel: level,
      rankName: rank,
      pointsInCurrentLevel: currentLevelPoints,
      pointsNeededForNextLevel: neededForNext,
      progressPercent: progress,
      totalPoints: points,
    );
  }

  static Future<int> incrementRa9003ViewCount() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _resolveRa9003Key();
    final current = prefs.getInt(key) ?? 0;
    final next = current + 1;
    await prefs.setInt(key, next);
    return next;
  }

  static Future<int> getRa9003ViewCount() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _resolveRa9003Key();
    int? count = prefs.getInt(key);
    if (count == null && key != _ra9003Key) {
      final legacy = prefs.getInt(_ra9003Key);
      if (legacy != null) {
        count = legacy;
        await prefs.setInt(key, legacy);
        await prefs.remove(_ra9003Key);
      }
    }
    return count ?? 0;
  }

  static Future<void> clearRa9003ViewCount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_resolveRa9003Key());
    await prefs.remove(_ra9003Key);
  }

  static int calculateStreakDays(List<HistoryItem> history) {
    if (history.isEmpty) return 0;

    // Map timestamps to unique local dates (ignoring time elements)
    final Set<DateTime> uniqueDates = history.map((item) {
      final t = item.timestamp.toLocal();
      return DateTime(t.year, t.month, t.day);
    }).toSet();

    final List<DateTime> sortedDates = uniqueDates.toList();
    sortedDates.sort((a, b) => a.compareTo(b));

    int maxStreak = 1;
    int currentStreak = 1;

    for (int i = 0; i < sortedDates.length - 1; i++) {
      final difference = sortedDates[i + 1].difference(sortedDates[i]).inDays;
      if (difference == 1) {
        currentStreak++;
        if (currentStreak > maxStreak) {
          maxStreak = currentStreak;
        }
      } else if (difference > 1) {
        currentStreak = 1;
      }
    }

    return maxStreak;
  }

  static Future<List<BadgeItem>> getBadges(List<HistoryItem> history) async {
    final int bioCount = history
        .where((e) => e.category.toUpperCase() == 'BIODEGRADABLE')
        .length;
    final int nonBioCount = history
        .where((e) => e.category.toUpperCase() == 'NON-BIODEGRADABLE')
        .length;
    final int recCount = history
        .where((e) => e.category.toUpperCase() == 'RECYCLABLE')
        .length;
    final int hazCount = history
        .where((e) => e.category.toUpperCase() == 'HAZARDOUS')
        .length;
    final int viewCount = await getRa9003ViewCount();
    final int streakCount = calculateStreakDays(history);

    return [
      BadgeItem(
        id: 'eco_novice',
        name: 'Eco Novice',
        description:
            'You\'ve taken the first active step toward a cleaner planet by registering and scanning solid waste.',
        icon: Icons.eco,
        color: const Color(0xFF2E7D32), // Emerald
        isUnlocked: history.isNotEmpty,
        currentProgress: history.isNotEmpty ? 1 : 0,
        targetProgress: 1,
        criteria: 'Perform your first waste scan with Binny.',
      ),
      BadgeItem(
        id: 'organic_alchemist',
        name: 'Organic Alchemist',
        description:
            'Master of organic cycles. Composting prevents biodegradable waste from releasing harmful methane gas.',
        icon: Icons.compost,
        color: const Color(0xFF1B5E20), // Forest Green
        isUnlocked: bioCount >= 15,
        currentProgress: bioCount,
        targetProgress: 15,
        criteria: 'Scan 15 biodegradable organic waste items.',
      ),
      BadgeItem(
        id: 'circular_champion',
        name: 'Circular Champion',
        description:
            'Closing the loop. Sorting recyclables correctly allows processing centers to convert trash back into raw materials.',
        icon: Icons.recycling,
        color: const Color(0xFF1565C0), // Sapphire Blue
        isUnlocked: recCount >= 15,
        currentProgress: recCount,
        targetProgress: 15,
        criteria: 'Scan 15 recyclable waste items (plastics, cans, glass).',
      ),
      BadgeItem(
        id: 'residual_ranger',
        name: 'Residual Ranger',
        description:
            'Properly disposing of non-biodegradable waste prevents urban flooding and protects our oceans from microplastics.',
        icon: Icons.delete_sweep_rounded,
        color: const Color(0xFFB71C1C), // Crimson Red
        isUnlocked: nonBioCount >= 15,
        currentProgress: nonBioCount,
        targetProgress: 15,
        criteria: 'Scan 15 non-biodegradable waste items (residuals).',
      ),
      BadgeItem(
        id: 'hazard_hero',
        name: 'Hazard Hero',
        description:
            'Shielding the environment. Keeping batteries and electronics out of regular trash prevents heavy metals from poisoning soils.',
        icon: Icons.bolt_outlined,
        color: const Color(0xFFE65100), // Amber/Orange
        isUnlocked: hazCount >= 8,
        currentProgress: hazCount,
        targetProgress: 8,
        criteria: 'Identify and properly route 8 hazardous items.',
      ),
      BadgeItem(
        id: 'ra9003_scholar',
        name: 'RA 9003 Scholar',
        description:
            'A legally empowered citizen. Understanding Republic Act 9003 gives you the knowledge to champion solid waste segregation rules.',
        icon: Icons.gavel_rounded,
        color: const Color(0xFF8D6E63), // Bronze
        isUnlocked: viewCount >= 10,
        currentProgress: viewCount,
        targetProgress: 10,
        criteria: 'Read the RA 9003 legislative references 10 times.',
      ),
      BadgeItem(
        id: 'clean_streak',
        name: 'Clean Streak',
        description:
            'Unstoppable eco habits. Success is built on minor daily routines, keeping waste out of landfills every day.',
        icon: Icons.local_fire_department,
        color: const Color(0xFFD84315), // Deep Orange/Sunset Red
        isUnlocked: streakCount >= 7,
        currentProgress: streakCount,
        targetProgress: 7,
        criteria: 'Properly classify waste on 7 consecutive days.',
      ),
    ];
  }

  static Future<List<BadgeItem>> checkNewBadgeUnlocks(
    List<HistoryItem> historyBeforeNewScan,
    List<HistoryItem> historyAfterNewScan,
  ) async {
    // 1. Calculate historical view count correctly:
    // When evaluating RA 9003 Scholar, the view count doesn't change due to a scan,
    // but this check handles streak, novice, and category milestone changes.
    final List<BadgeItem> oldBadges = await getBadges(historyBeforeNewScan);
    final List<BadgeItem> newBadges = await getBadges(historyAfterNewScan);

    final List<BadgeItem> newlyUnlocked = [];

    for (int i = 0; i < oldBadges.length; i++) {
      final oldB = oldBadges[i];
      final newB = newBadges[i];

      if (!oldB.isUnlocked && newB.isUnlocked) {
        newlyUnlocked.add(newB);
      }
    }

    return newlyUnlocked;
  }
}
