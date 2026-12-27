import 'package:flutter/material.dart';

class ScanResult {
  final String name;
  final String category;
  final IconData icon;
  final String description;
  final Color categoryColor;
  final String? tip;
  final List<String> preparationSteps;
  final List<Map<String, String>> secondaryTips;

  ScanResult({
    required this.name,
    required this.category,
    required this.icon,
    required this.description,
    required this.categoryColor,
    this.tip,
    this.preparationSteps = const [],
    this.secondaryTips = const [],
  });
}
