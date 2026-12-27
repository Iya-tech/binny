import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    return HistoryItem(
      id:
          json['id']?.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name']?.toString() ?? 'Unknown',
      category: json['category']?.toString() ?? 'NON-BIODEGRADABLE',
      description: json['description']?.toString() ?? '',
      imagePath: json['imagePath']?.toString() ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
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
                "title": e['title']?.toString() ?? "",
                "description": e['description']?.toString() ?? "",
              };
            }
            return {"title": "General Tip", "description": e.toString()};
          }).toList() ??
          [],
    );
  }
}

class HistoryService {
  static const String _legacyStorageKey = 'binny_scan_history';
  static const int _maxHistoryItems = 200;

  /// Broadcasts whenever scan history changes so tabs stay synchronized.
  static final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  static void _notifyChanged() {
    changeNotifier.value++;
  }

  static String _resolveStorageKey() {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        return '${_legacyStorageKey}_$uid';
      }
    } catch (_) {
      // Firebase may not be initialized in unit tests; fall back to default key.
    }
    return _legacyStorageKey;
  }

  // Get all history items sorted by newest first
  static Future<List<HistoryItem>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs
        .reload(); // Force reload from disk to prevent stale cache issues

    final storageKey = _resolveStorageKey();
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

    if (historyJson == null) {
      return [];
    }

    try {
      final List<dynamic> decodedList = jsonDecode(historyJson);
      final items = decodedList
          .map((item) => HistoryItem.fromJson(item))
          .toList();
      items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return items;
    } catch (e) {
      debugPrint('Error decoding history: $e');
      return [];
    }
  }

  // Add a new item to history (capped to prevent unbounded storage growth)
  static Future<void> addHistoryItem(HistoryItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final List<HistoryItem> currentHistory = await getHistory();

    currentHistory.insert(0, item);
    if (currentHistory.length > _maxHistoryItems) {
      currentHistory.removeRange(_maxHistoryItems, currentHistory.length);
    }

    final String encodedList = jsonEncode(
      currentHistory.map((e) => e.toJson()).toList(),
    );
    await prefs.setString(_resolveStorageKey(), encodedList);
    _notifyChanged();
  }

  // Update an existing item in history
  static Future<void> updateHistoryItem(HistoryItem updatedItem) async {
    final prefs = await SharedPreferences.getInstance();
    final List<HistoryItem> currentHistory = await getHistory();

    final index = currentHistory.indexWhere(
      (item) => item.id == updatedItem.id,
    );
    if (index != -1) {
      currentHistory[index] = updatedItem;
      final String encodedList = jsonEncode(
        currentHistory.map((e) => e.toJson()).toList(),
      );
      await prefs.setString(_resolveStorageKey(), encodedList);
      _notifyChanged();
    }
  }

  // Clear all history for the current user
  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_resolveStorageKey());
    _notifyChanged();
  }

  // Delete a specific history item
  static Future<void> deleteHistoryItem(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final List<HistoryItem> currentHistory = await getHistory();

    currentHistory.removeWhere((item) => item.id == id);

    final String encodedList = jsonEncode(
      currentHistory.map((e) => e.toJson()).toList(),
    );
    await prefs.setString(_resolveStorageKey(), encodedList);
    _notifyChanged();
  }
}
