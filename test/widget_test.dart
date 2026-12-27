import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:binny_mobapp/screens/about_screen.dart';
import 'package:binny_mobapp/screens/success_screen.dart';
import 'package:binny_mobapp/services/gamification_service.dart';
import 'package:binny_mobapp/services/gemini_service.dart';
import 'package:binny_mobapp/services/history_service.dart';
import 'package:binny_mobapp/theme/app_theme.dart';
import 'package:binny_mobapp/widgets/binny_bottom_nav.dart';

HistoryItem _makeItem({
  required String id,
  required String category,
  required DateTime timestamp,
  String name = 'Test Item',
}) {
  return HistoryItem(
    id: id,
    name: name,
    category: category,
    description: 'Dispose properly.',
    imagePath: '',
    timestamp: timestamp,
    preparationSteps: const ['Step 1'],
    secondaryTips: const [
      {'title': 'Impact', 'description': 'Helps the planet.'},
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('GeminiService parsing & normalization', () {
    test('normalizes category variants to the 4 canonical RA 9003 values', () {
      expect(GeminiService.normalizeCategory('BIODEGRADABLE'), 'BIODEGRADABLE');
      expect(GeminiService.normalizeCategory('organic waste'), 'BIODEGRADABLE');
      expect(
        GeminiService.normalizeCategory('non biodegradable'),
        'NON-BIODEGRADABLE',
      );
      expect(GeminiService.normalizeCategory('RESIDUAL'), 'NON-BIODEGRADABLE');
      expect(GeminiService.normalizeCategory('recyclables'), 'RECYCLABLE');
      expect(GeminiService.normalizeCategory('e-waste'), 'HAZARDOUS');
      expect(GeminiService.normalizeCategory(''), 'NON-BIODEGRADABLE');
    });

    test('parses raw, single-line fenced, and prose-wrapped JSON cleanly', () {
      final raw = GeminiService.parseJsonResponse('{"name":"Bottle"}');
      expect(raw['name'], 'Bottle');

      final singleLineFence = GeminiService.parseJsonResponse(
        '```json {"name":"Can","category":"RECYCLABLE"} ```',
      );
      expect(singleLineFence['name'], 'Can');
      expect(singleLineFence['category'], 'RECYCLABLE');

      final proseWrapped = GeminiService.parseJsonResponse(
        'Here is the result:\n{"name":"Peel","category":"BIODEGRADABLE"}\nDone!',
      );
      expect(proseWrapped['name'], 'Peel');
    });

    test('detects PNG, WebP, GIF, and JPEG magic bytes', () {
      expect(
        GeminiService.detectMimeType(
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D]),
        ),
        'image/png',
      );
      expect(
        GeminiService.detectMimeType(
          Uint8List.fromList([
            0x52,
            0x49,
            0x46,
            0x46,
            0x00,
            0x00,
            0x00,
            0x00,
            0x57,
            0x45,
            0x42,
            0x50,
          ]),
        ),
        'image/webp',
      );
      expect(
        GeminiService.detectMimeType(Uint8List.fromList([0x47, 0x49, 0x46])),
        'image/gif',
      );
      expect(
        GeminiService.detectMimeType(Uint8List.fromList([0xFF, 0xD8, 0xFF])),
        'image/jpeg',
      );
    });
  });

  group('GamificationService', () {
    test('returns expected base points per waste category', () {
      expect(GamificationService.getPointsForCategory('BIODEGRADABLE'), 10);
      expect(GamificationService.getPointsForCategory('NON-BIODEGRADABLE'), 10);
      expect(GamificationService.getPointsForCategory('RECYCLABLE'), 15);
      expect(GamificationService.getPointsForCategory('HAZARDOUS'), 25);
      expect(GamificationService.getPointsForCategory('unknown'), 10);
    });

    test('computes streak multipliers accurately', () {
      expect(GamificationService.getStreakMultiplier(1), 1.0);
      expect(GamificationService.getStreakMultiplier(2), 1.0);
      expect(GamificationService.getStreakMultiplier(3), 1.2);
      expect(GamificationService.getStreakMultiplier(5), 1.2);
      expect(GamificationService.getStreakMultiplier(6), 1.5);
    });

    test('calculates active current streak and resets if missed > 1 day', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10);
      final activeHistory = [
        _makeItem(
          id: '1',
          category: 'RECYCLABLE',
          timestamp: today.subtract(const Duration(days: 2)),
        ),
        _makeItem(
          id: '2',
          category: 'BIODEGRADABLE',
          timestamp: today.subtract(const Duration(days: 1)),
        ),
        _makeItem(id: '3', category: 'HAZARDOUS', timestamp: today),
      ];
      expect(GamificationService.calculateCurrentStreak(activeHistory), 3);

      final staleHistory = [
        _makeItem(
          id: 'old',
          category: 'RECYCLABLE',
          timestamp: today.subtract(const Duration(days: 4)),
        ),
      ];
      expect(GamificationService.calculateCurrentStreak(staleHistory), 0);
    });

    test('applies streak multiplier when calculating total points', () {
      final base = DateTime(2026, 6, 1, 9);
      final items = [
        _makeItem(id: '1', category: 'BIODEGRADABLE', timestamp: base), // 10
        _makeItem(
          id: '2',
          category: 'BIODEGRADABLE',
          timestamp: base.add(const Duration(days: 1)),
        ), // 10
        _makeItem(
          id: '3',
          category: 'BIODEGRADABLE',
          timestamp: base.add(const Duration(days: 2)),
        ), // 10 * 1.2 = 12
      ];
      expect(GamificationService.calculateTotalPoints(items), 32);
    });

    test('maps points to Eco-Rank levels and clamps negatives', () {
      expect(GamificationService.getLevelInfo(-50).currentLevel, 1);
      expect(GamificationService.getLevelInfo(-50).totalPoints, 0);
      expect(GamificationService.getLevelInfo(0).rankName, 'Eco Novice');
      expect(GamificationService.getLevelInfo(100).currentLevel, 2);
      expect(GamificationService.getLevelInfo(100).rankName, 'Waste Warrior');
      expect(GamificationService.getLevelInfo(300).currentLevel, 3);
      expect(
        GamificationService.getLevelInfo(300).rankName,
        'Green Ambassador',
      );
      expect(GamificationService.getLevelInfo(650).currentLevel, 4);
      expect(GamificationService.getLevelInfo(650).rankName, 'Eco Sentinel');
    });

    test(
      'retains earned XP and unlocked badges even after history deletion',
      () async {
        final after = [
          _makeItem(
            id: 'first',
            category: 'HAZARDOUS',
            timestamp: DateTime.now(),
          ),
        ];

        final earnedPts = await GamificationService.getPersistentTotalPoints(
          after,
        );
        expect(earnedPts, 25);

        final unlocked = await GamificationService.checkNewBadgeUnlocks(
          const [],
          after,
        );
        expect(unlocked.map((b) => b.id), contains('eco_novice'));

        // Even if the user clears history, XP & unlocked badge persist and never re-pop
        final ptsAfterDelete =
            await GamificationService.getPersistentTotalPoints(const []);
        expect(ptsAfterDelete, 25);

        // Subsequent new scans after clearing history must immediately add new XP
        final nextScan = [
          _makeItem(
            id: 'second',
            category: 'BIODEGRADABLE',
            timestamp: DateTime.now(),
          ),
        ];
        final ptsAfterNewScan =
            await GamificationService.getPersistentTotalPoints(nextScan);
        expect(ptsAfterNewScan, 35);

        // Re-reading with the same scan must stay idempotent (no double-awarding)
        final ptsIdempotent =
            await GamificationService.getPersistentTotalPoints(nextScan);
        expect(ptsIdempotent, 35);

        final badgesAfterDelete = await GamificationService.getBadges(const []);
        final novice = badgesAfterDelete.firstWhere(
          (b) => b.id == 'eco_novice',
        );
        expect(novice.isUnlocked, isTrue);

        final secondUnlock = await GamificationService.checkNewBadgeUnlocks(
          const [],
          after,
        );
        expect(secondUnlock, isEmpty);
      },
    );

    test(
      'migrates legacy unscoped RA 9003 count even when increment is called first',
      () async {
        SharedPreferences.setMockInitialValues({'ra_9003_view_count': 7});
        final incremented = await GamificationService.incrementRa9003ViewCount(
          uid: 'user_abc',
        );
        expect(incremented, 8);
        expect(
          await GamificationService.getRa9003ViewCount(uid: 'user_abc'),
          8,
        );
      },
    );

    test('unlocks RA 9003 Scholar after 10 views', () async {
      for (int i = 0; i < 10; i++) {
        await GamificationService.incrementRa9003ViewCount();
      }
      final badges = await GamificationService.getBadges(const []);
      final scholar = badges.firstWhere((b) => b.id == 'ra9003_scholar');
      expect(scholar.isUnlocked, isTrue);
      expect(scholar.currentProgress, 10);
    });
  });

  group('HistoryService', () {
    test(
      'stores, sorts newest-first, updates, deletes, and notifies',
      () async {
        int notifications = 0;
        void listener() => notifications++;
        HistoryService.changeNotifier.addListener(listener);
        addTearDown(
          () => HistoryService.changeNotifier.removeListener(listener),
        );

        final older = _makeItem(
          id: '1',
          name: 'Banana Peel',
          category: 'BIODEGRADABLE',
          timestamp: DateTime(2026, 6, 1, 8),
        );
        final newer = _makeItem(
          id: '2',
          name: 'PET Bottle',
          category: 'RECYCLABLE',
          timestamp: DateTime(2026, 6, 2, 14),
        );

        await Future.wait([
          HistoryService.addHistoryItem(older),
          HistoryService.addHistoryItem(newer),
        ]);

        final list = await HistoryService.getHistory();
        expect(list.length, 2);
        expect(list.first.id, '2');
        expect(notifications, 2);

        await HistoryService.deleteHistoryItem('2');
        final afterDelete = await HistoryService.getHistory();
        expect(afterDelete.length, 1);
        expect(afterDelete.first.id, '1');

        await HistoryService.clearHistory();
        expect(await HistoryService.getHistory(), isEmpty);
      },
    );

    test('skips corrupt JSON entries and normalizes legacy categories', () async {
      SharedPreferences.setMockInitialValues({
        'binny_scan_history':
            '["not-an-object", {"id":"ok","name":"Glass Jar","category":"recyclables","description":"Rinse first","imagePath":"","timestamp":12345}]',
      });
      final items = await HistoryService.getHistory();
      expect(items.length, 1);
      expect(items.first.id, 'ok');
      expect(items.first.name, 'Glass Jar');
      expect(items.first.category, 'RECYCLABLE');
    });
  });

  group('AppTheme category tokens', () {
    test('provides consistent semantic colors and labels', () {
      expect(AppTheme.getCategoryColor('BIODEGRADABLE'), AppTheme.bioColor);
      expect(AppTheme.getCategoryColor('RECYCLABLE'), AppTheme.recyclableColor);
      expect(
        AppTheme.getCategoryColor('NON-BIODEGRADABLE'),
        AppTheme.nonBioColor,
      );
      expect(AppTheme.getCategoryColor('HAZARDOUS'), AppTheme.hazardousColor);
      expect(
        AppTheme.getCategoryDisplayName('NON-BIODEGRADABLE'),
        'Non-Biodegradable',
      );
    });
  });

  group('Widget smoke & narrow-viewport overflow tests', () {
    testWidgets('SuccessScreen handles empty email without overflow at 320px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: SuccessScreen(email: '')),
      );
      expect(find.text('Success!'), findsOneWidget);
      expect(find.text('Back to Login'), findsOneWidget);
    });

    testWidgets('BinnyBottomNav renders cleanly at 320px width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: BinnyBottomNav(activeIndex: 2))),
      );
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('AboutScreen renders Binny mission and RA 9003 section', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
      expect(find.text('About Binny'), findsOneWidget);
      expect(find.text('Republic Act No. 9003'), findsOneWidget);
    });
  });
}
