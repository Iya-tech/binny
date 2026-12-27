import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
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
  static const String _unlockedBadgesKey = 'binny_unlocked_badges';
  static const String _highWaterPointsKey = 'binny_high_water_points';
  static const String _lifetimePointsKey = 'binny_lifetime_points';
  static const String _awardedScanIdsKey = 'binny_awarded_scan_ids';
  static const int _maxTrackedAwardedIds = 2000;

  static Future<void> _pointsQueue = Future<void>.value();

  static Future<T> _enqueuePoints<T>(Future<T> Function() action) {
    final next = _pointsQueue.then((_) => action());
    _pointsQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  static String _scopedKey(String base, {String? uid}) {
    final effectiveUid = uid ?? HistoryService.currentUid();
    if (effectiveUid != null && effectiveUid.isNotEmpty) {
      return '${base}_$effectiveUid';
    }
    return base;
  }

  /// Normalizes a timestamp to a UTC calendar day so DST transitions
  /// (23-hour / 25-hour local days) never corrupt `.inDays` streak math.
  static DateTime _utcDay(DateTime timestamp) {
    final local = timestamp.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  static int getPointsForCategory(String category) {
    switch (AppTheme.normalizeCategory(category)) {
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

    final Set<DateTime> uniqueDates = history
        .map((item) => _utcDay(item.timestamp))
        .toSet();

    final List<DateTime> sortedDates = uniqueDates.toList()
      ..sort((a, b) => a.compareTo(b));

    int runningStreak = 1;
    for (int i = 0; i < sortedDates.length - 1; i++) {
      final difference = sortedDates[i + 1].difference(sortedDates[i]).inDays;
      if (difference == 1) {
        runningStreak++;
      } else if (difference > 1) {
        runningStreak = 1;
      }
    }

    final today = _utcDay(DateTime.now());
    final lastScanDate = sortedDates.last;
    final diffFromToday = today.difference(lastScanDate).inDays;

    if (diffFromToday > 1) {
      return 0;
    }

    return runningStreak;
  }

  static int calculateTotalPoints(List<HistoryItem> history) {
    if (history.isEmpty) return 0;

    final List<HistoryItem> sortedHistory = List.from(history)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    int total = 0;
    int runningStreak = 0;
    DateTime? lastDate;

    for (final item in sortedHistory) {
      final date = _utcDay(item.timestamp);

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

  /// Returns persistent lifetime points. Tracks awarded scan IDs so deleting
  /// or clearing scan history never demotes the user's rank, while every
  /// subsequent new scan still increments lifetime XP immediately.
  static Future<int> getPersistentTotalPoints(
    List<HistoryItem> history, {
    String? uid,
  }) {
    return _enqueuePoints(() async {
      final prefs = await SharedPreferences.getInstance();
      final lifetimeKey = _scopedKey(_lifetimePointsKey, uid: uid);
      final awardedIdsKey = _scopedKey(_awardedScanIdsKey, uid: uid);
      final legacyHighWaterKey = _scopedKey(_highWaterPointsKey, uid: uid);

      final int? storedLifetime = prefs.getInt(lifetimeKey);
      final int legacyHighWater = prefs.getInt(legacyHighWaterKey) ?? 0;
      final List<String> existingAwardedList =
          prefs.getStringList(awardedIdsKey) ?? const [];
      final Set<String> awardedIds = existingAwardedList.toSet();

      final List<HistoryItem> sortedHistory = List.from(history)
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

      int runningStreak = 0;
      DateTime? lastDate;
      int totalFromHistory = 0;
      int newlyAwardedPoints = 0;
      final List<String> newIds = [];

      for (final item in sortedHistory) {
        final date = _utcDay(item.timestamp);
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

        final pts =
            (getPointsForCategory(item.category) *
                    getStreakMultiplier(runningStreak))
                .round();
        totalFromHistory += pts;
        if (!awardedIds.contains(item.id)) {
          newlyAwardedPoints += pts;
          newIds.add(item.id);
        }
      }

      if (storedLifetime == null) {
        final int initialLifetime = totalFromHistory > legacyHighWater
            ? totalFromHistory
            : legacyHighWater;
        final List<String> initialAwarded = [...existingAwardedList, ...newIds];
        final trimmed = initialAwarded.length > _maxTrackedAwardedIds
            ? initialAwarded.sublist(
                initialAwarded.length - _maxTrackedAwardedIds,
              )
            : initialAwarded;
        await prefs.setInt(lifetimeKey, initialLifetime);
        await prefs.setStringList(awardedIdsKey, trimmed);
        if (legacyHighWater > 0) {
          await prefs.remove(legacyHighWaterKey);
        }
        return initialLifetime;
      }

      int updated = storedLifetime;
      if (newIds.isNotEmpty) {
        updated += newlyAwardedPoints;
        if (totalFromHistory > updated) {
          updated = totalFromHistory;
        }
        final List<String> nextAwarded = [...existingAwardedList, ...newIds];
        final trimmed = nextAwarded.length > _maxTrackedAwardedIds
            ? nextAwarded.sublist(nextAwarded.length - _maxTrackedAwardedIds)
            : nextAwarded;
        await prefs.setInt(lifetimeKey, updated);
        await prefs.setStringList(awardedIdsKey, trimmed);
        return updated;
      }

      if (totalFromHistory > updated) {
        updated = totalFromHistory;
        await prefs.setInt(lifetimeKey, updated);
      }
      return updated;
    });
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

    for (final item in items) {
      final date = _utcDay(item.timestamp);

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

  static LevelInfo getLevelInfo(int rawPoints) {
    final int points = rawPoints < 0 ? 0 : rawPoints;
    int level = 1;
    String rank = 'Eco Novice';
    int currentLevelPoints = 0;
    int neededForNext = 100;
    double progress = 0.0;

    if (points < 100) {
      level = 1;
      rank = 'Eco Novice';
      currentLevelPoints = points;
      neededForNext = 100;
      progress = points / 100.0;
    } else if (points < 300) {
      level = 2;
      rank = 'Waste Warrior';
      currentLevelPoints = points - 100;
      neededForNext = 200;
      progress = currentLevelPoints / 200.0;
    } else if (points < 600) {
      level = 3;
      rank = 'Green Ambassador';
      currentLevelPoints = points - 300;
      neededForNext = 300;
      progress = currentLevelPoints / 300.0;
    } else {
      level = 4;
      rank = 'Eco Sentinel';
      currentLevelPoints = points - 600;
      neededForNext = 1000;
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

  static Future<int> incrementRa9003ViewCount({String? uid}) async {
    // Run getter first so any legacy unscoped count migrates before incrementing.
    final current = await getRa9003ViewCount(uid: uid);
    final prefs = await SharedPreferences.getInstance();
    final key = _scopedKey(_ra9003Key, uid: uid);
    final next = current + 1;
    await prefs.setInt(key, next);
    HistoryService.notifyChanged();
    return next;
  }

  static Future<int> getRa9003ViewCount({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final key = _scopedKey(_ra9003Key, uid: uid);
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

  static Future<void> clearUserGamificationData({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedKey(_ra9003Key, uid: uid));
    await prefs.remove(_ra9003Key);
    await prefs.remove(_scopedKey(_unlockedBadgesKey, uid: uid));
    await prefs.remove(_scopedKey(_highWaterPointsKey, uid: uid));
    await prefs.remove(_scopedKey(_lifetimePointsKey, uid: uid));
    await prefs.remove(_scopedKey(_awardedScanIdsKey, uid: uid));
  }

  static int calculateStreakDays(List<HistoryItem> history) {
    if (history.isEmpty) return 0;

    final Set<DateTime> uniqueDates = history
        .map((item) => _utcDay(item.timestamp))
        .toSet();

    final List<DateTime> sortedDates = uniqueDates.toList()
      ..sort((a, b) => a.compareTo(b));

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

  static Future<Set<String>> _getPersistedUnlockedBadgeIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_scopedKey(_unlockedBadgesKey)) ?? const [])
        .toSet();
  }

  static Future<void> _persistUnlockedBadgeIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_scopedKey(_unlockedBadgesKey), ids.toList());
  }

  static Future<List<BadgeItem>> getBadges(
    List<HistoryItem> history, {
    bool persistUnlocks = true,
  }) async {
    final int bioCount = history
        .where((e) => AppTheme.normalizeCategory(e.category) == 'BIODEGRADABLE')
        .length;
    final int nonBioCount = history
        .where(
          (e) => AppTheme.normalizeCategory(e.category) == 'NON-BIODEGRADABLE',
        )
        .length;
    final int recCount = history
        .where((e) => AppTheme.normalizeCategory(e.category) == 'RECYCLABLE')
        .length;
    final int hazCount = history
        .where((e) => AppTheme.normalizeCategory(e.category) == 'HAZARDOUS')
        .length;
    final int viewCount = await getRa9003ViewCount();
    final int streakCount = calculateStreakDays(history);
    final Set<String> persisted = await _getPersistedUnlockedBadgeIds();

    final badges = [
      BadgeItem(
        id: 'eco_novice',
        name: 'Eco Novice',
        description:
            'You\'ve taken the first active step toward a cleaner planet by registering and scanning solid waste.',
        icon: Icons.eco_rounded,
        color: const Color(0xFF2E7D32),
        isUnlocked: history.isNotEmpty || persisted.contains('eco_novice'),
        currentProgress:
            (history.isNotEmpty || persisted.contains('eco_novice')) ? 1 : 0,
        targetProgress: 1,
        criteria: 'Perform your first waste scan with Binny.',
      ),
      BadgeItem(
        id: 'organic_alchemist',
        name: 'Organic Alchemist',
        description:
            'Master of organic cycles. Composting prevents biodegradable waste from releasing harmful methane gas.',
        icon: Icons.compost_rounded,
        color: const Color(0xFF1B5E20),
        isUnlocked: bioCount >= 15 || persisted.contains('organic_alchemist'),
        currentProgress: persisted.contains('organic_alchemist')
            ? (bioCount < 15 ? 15 : bioCount)
            : bioCount,
        targetProgress: 15,
        criteria: 'Scan 15 biodegradable organic waste items.',
      ),
      BadgeItem(
        id: 'circular_champion',
        name: 'Circular Champion',
        description:
            'Closing the loop. Sorting recyclables correctly allows processing centers to convert trash back into raw materials.',
        icon: Icons.recycling_rounded,
        color: const Color(0xFF1565C0),
        isUnlocked: recCount >= 15 || persisted.contains('circular_champion'),
        currentProgress: persisted.contains('circular_champion')
            ? (recCount < 15 ? 15 : recCount)
            : recCount,
        targetProgress: 15,
        criteria: 'Scan 15 recyclable waste items (plastics, cans, glass).',
      ),
      BadgeItem(
        id: 'residual_ranger',
        name: 'Residual Ranger',
        description:
            'Properly disposing of non-biodegradable waste prevents urban flooding and protects our oceans from microplastics.',
        icon: Icons.delete_sweep_rounded,
        color: const Color(0xFFB71C1C),
        isUnlocked: nonBioCount >= 15 || persisted.contains('residual_ranger'),
        currentProgress: persisted.contains('residual_ranger')
            ? (nonBioCount < 15 ? 15 : nonBioCount)
            : nonBioCount,
        targetProgress: 15,
        criteria: 'Scan 15 non-biodegradable waste items (residuals).',
      ),
      BadgeItem(
        id: 'hazard_hero',
        name: 'Hazard Hero',
        description:
            'Shielding the environment. Keeping batteries and electronics out of regular trash prevents heavy metals from poisoning soils.',
        icon: Icons.bolt_rounded,
        color: const Color(0xFFE65100),
        isUnlocked: hazCount >= 8 || persisted.contains('hazard_hero'),
        currentProgress: persisted.contains('hazard_hero')
            ? (hazCount < 8 ? 8 : hazCount)
            : hazCount,
        targetProgress: 8,
        criteria: 'Identify and properly route 8 hazardous items.',
      ),
      BadgeItem(
        id: 'ra9003_scholar',
        name: 'RA 9003 Scholar',
        description:
            'A legally empowered citizen. Understanding Republic Act 9003 gives you the knowledge to champion solid waste segregation rules.',
        icon: Icons.gavel_rounded,
        color: const Color(0xFF8D6E63),
        isUnlocked: viewCount >= 10 || persisted.contains('ra9003_scholar'),
        currentProgress: persisted.contains('ra9003_scholar')
            ? (viewCount < 10 ? 10 : viewCount)
            : viewCount,
        targetProgress: 10,
        criteria: 'Read the RA 9003 legislative references 10 times.',
      ),
      BadgeItem(
        id: 'clean_streak',
        name: 'Clean Streak',
        description:
            'Unstoppable eco habits. Success is built on minor daily routines, keeping waste out of landfills every day.',
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFFD84315),
        isUnlocked: streakCount >= 7 || persisted.contains('clean_streak'),
        currentProgress: persisted.contains('clean_streak')
            ? (streakCount < 7 ? 7 : streakCount)
            : streakCount,
        targetProgress: 7,
        criteria: 'Properly classify waste on 7 consecutive days.',
      ),
    ];

    if (persistUnlocks) {
      final newlyPersisted = {...persisted};
      for (final b in badges) {
        if (b.isUnlocked) newlyPersisted.add(b.id);
      }
      if (newlyPersisted.length != persisted.length) {
        await _persistUnlockedBadgeIds(newlyPersisted);
      }
    }

    return badges;
  }

  static Future<List<BadgeItem>> checkNewBadgeUnlocks(
    List<HistoryItem> historyBeforeNewScan,
    List<HistoryItem> historyAfterNewScan,
  ) async {
    final persistedBefore = await _getPersistedUnlockedBadgeIds();
    final List<BadgeItem> oldBadges = await getBadges(
      historyBeforeNewScan,
      persistUnlocks: false,
    );
    final List<BadgeItem> newBadges = await getBadges(
      historyAfterNewScan,
      persistUnlocks: true,
    );

    final List<BadgeItem> newlyUnlocked = [];

    for (int i = 0; i < oldBadges.length; i++) {
      final oldB = oldBadges[i];
      final newB = newBadges[i];

      if (!oldB.isUnlocked &&
          !persistedBefore.contains(newB.id) &&
          newB.isUnlocked) {
        newlyUnlocked.add(newB);
      }
    }

    return newlyUnlocked;
  }
}
