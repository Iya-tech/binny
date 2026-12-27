import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

class HistoryItem {
  final String id;
  final String name;
  final String category;
  final String description;
  final String imagePath;
  final DateTime timestamp;
  final List<String> preparationSteps;
  final List<Map<String, String>> secondaryTips;

  HistoryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.imagePath,
    required this.timestamp,
    this.preparationSteps = const [],
    this.secondaryTips = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'description': description,
      'imagePath': imagePath,
      'timestamp': timestamp.toIso8601String(),
      'preparationSteps': preparationSteps,
      'secondaryTips': secondaryTips,
    };
  }

  factory HistoryItem.fromJson(Map<String, dynamic> json) {
    final tsRaw = json['timestamp']?.toString();
    return HistoryItem(
      id:
          json['id']?.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name']?.toString() ?? 'Unknown',
      category: AppTheme.normalizeCategory(json['category']?.toString()),
      description: json['description']?.toString() ?? '',
      imagePath: json['imagePath']?.toString() ?? '',
      timestamp: tsRaw != null
          ? DateTime.tryParse(tsRaw) ?? DateTime.now()
          : DateTime.now(),
      preparationSteps:
          (json['preparationSteps'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      secondaryTips:
          (json['secondaryTips'] as List<dynamic>?)?.map((e) {
            if (e is Map) {
              return {
                'title': e['title']?.toString() ?? '',
                'description': e['description']?.toString() ?? '',
              };
            }
            return {'title': 'General Tip', 'description': e.toString()};
          }).toList() ??
          [],
    );
  }
}

class HistoryService {
  static const String _legacyStorageKey = 'binny_scan_history';
  static const int _maxHistoryItems = 200;

  /// Broadcasts whenever scan history or eco-stats change so all tabs stay synced.
  static final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  /// Serializes read-modify-write mutations to prevent concurrent race conditions.
  static Future<void> _mutationQueue = Future<void>.value();

  static void notifyChanged() {
    changeNotifier.value++;
  }

  static Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _mutationQueue.then((_) => action());
    _mutationQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  static String? currentUid() {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) return uid;
    } catch (_) {
      // Firebase may not be initialized in unit tests.
    }
    return null;
  }

  static String _resolveStorageKey({String? uid}) {
    final effectiveUid = uid ?? currentUid();
    if (effectiveUid != null && effectiveUid.isNotEmpty) {
      return '${_legacyStorageKey}_$effectiveUid';
    }
    return _legacyStorageKey;
  }

  static Future<void> _deleteLocalFileIfOwned(String path) async {
    if (kIsWeb || path.isEmpty) return;
    if (path.startsWith('http') || path.startsWith('blob:')) return;
    if (!path.contains('binny_scan_')) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Failed to clean up local scan file: $e');
    }
  }

  static Future<List<HistoryItem>> _readInternal({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();

    final storageKey = _resolveStorageKey(uid: uid);
    String? historyJson = prefs.getString(storageKey);

    // One-time seamless migration for existing installs upgrading to user-scoped keys
    if (historyJson == null && storageKey != _legacyStorageKey) {
      final legacyJson = prefs.getString(_legacyStorageKey);
      if (legacyJson != null && legacyJson.isNotEmpty) {
        historyJson = legacyJson;
        await prefs.setString(storageKey, legacyJson);
        await prefs.remove(_legacyStorageKey);
      }
    }

    if (historyJson == null || historyJson.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(historyJson);
      if (decoded is! List) return [];

      // Parse item-by-item so one corrupt record never wipes valid history
      final List<HistoryItem> items = [];
      for (final raw in decoded) {
        if (raw is Map<String, dynamic>) {
          try {
            items.add(HistoryItem.fromJson(raw));
          } catch (e) {
            debugPrint('Skipping corrupt history entry: $e');
          }
        } else if (raw is Map) {
          try {
            items.add(HistoryItem.fromJson(Map<String, dynamic>.from(raw)));
          } catch (e) {
            debugPrint('Skipping corrupt history entry: $e');
          }
        }
      }
      items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return items;
    } catch (e) {
      debugPrint('Error decoding history JSON: $e');
      return [];
    }
  }

  // Get all history items sorted by newest first
  static Future<List<HistoryItem>> getHistory({String? uid}) {
    return _enqueue(() => _readInternal(uid: uid));
  }

  // Add a new item to history (serialized & capped to prevent unbounded growth)
  static Future<void> addHistoryItem(HistoryItem item, {String? uid}) {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final List<HistoryItem> currentHistory = await _readInternal(uid: uid);

      currentHistory.insert(0, item);
      if (currentHistory.length > _maxHistoryItems) {
        final evicted = currentHistory.sublist(_maxHistoryItems);
        currentHistory.removeRange(_maxHistoryItems, currentHistory.length);
        for (final old in evicted) {
          await _deleteLocalFileIfOwned(old.imagePath);
        }
      }

      final String encodedList = jsonEncode(
        currentHistory.map((e) => e.toJson()).toList(),
      );
      await prefs.setString(_resolveStorageKey(uid: uid), encodedList);
      notifyChanged();
    });
  }

  // Update an existing item in history (explicit uid prevents cross-account mutation)
  static Future<void> updateHistoryItem(
    HistoryItem updatedItem, {
    String? uid,
    bool deletePreviousLocalFile = false,
  }) {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final List<HistoryItem> currentHistory = await _readInternal(uid: uid);

      final index = currentHistory.indexWhere(
        (item) => item.id == updatedItem.id,
      );
      if (index != -1) {
        final previousPath = currentHistory[index].imagePath;
        currentHistory[index] = updatedItem;
        final String encodedList = jsonEncode(
          currentHistory.map((e) => e.toJson()).toList(),
        );
        await prefs.setString(_resolveStorageKey(uid: uid), encodedList);
        if (deletePreviousLocalFile && previousPath != updatedItem.imagePath) {
          await _deleteLocalFileIfOwned(previousPath);
        }
        notifyChanged();
      }
    });
  }

  // Clear all history for the current user and remove owned local scan images
  static Future<void> clearHistory({String? uid}) {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final currentHistory = await _readInternal(uid: uid);
      for (final item in currentHistory) {
        await _deleteLocalFileIfOwned(item.imagePath);
      }
      await prefs.remove(_resolveStorageKey(uid: uid));
      notifyChanged();
    });
  }

  // Delete a specific history item and its owned local scan file
  static Future<void> deleteHistoryItem(String id, {String? uid}) {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final List<HistoryItem> currentHistory = await _readInternal(uid: uid);

      final removed = currentHistory.where((item) => item.id == id).toList();
      currentHistory.removeWhere((item) => item.id == id);

      final String encodedList = jsonEncode(
        currentHistory.map((e) => e.toJson()).toList(),
      );
      await prefs.setString(_resolveStorageKey(uid: uid), encodedList);
      for (final item in removed) {
        await _deleteLocalFileIfOwned(item.imagePath);
      }
      notifyChanged();
    });
  }
}
