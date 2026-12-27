import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Brand Colors
  static const Color primary = Color(0xFF0D631B);
  static const Color primaryContainer = Color(0xFF2E7D32);
  static const Color secondaryContainer = Color(0xFFACF4A4);
  static const Color onSecondaryContainer = Color(0xFF307231);

  // Surface Colors - Ultra-light mint-white palette (accessibility & contrast optimized)
  static const Color surface = Color(
    0xFFF4F8F5,
  ); // Extremely soft, pleasing light mint-white
  static const Color surfaceContainerHigh = Color(
    0xFFE3EDE5,
  ); // soft sage highlight
  static const Color surfaceContainerLow = Color(
    0xFFFAFCFA,
  ); // Crisp, near-white organic tone

  // Content Colors
  static const Color onSurface = Color(0xFF1A1C1C);
  static const Color onSurfaceVariant = Color(0xFF40493D);
  static const Color outlineVariant = Color(0xFFBFCABA);
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onError = Colors.white;

  // Semantic Waste Category Colors
  static const Color bioColor = Color(0xFF2E7D32);
  static const Color recyclableColor = Color(0xFF1565C0);
  static const Color nonBioColor = Color(0xFFB71C1C);
  static const Color hazardousColor = Color(0xFFE65100);

  static const List<Color> bioGradientColors = [
    Color(0xFF1B5E20),
    Color(0xFF388E3C),
  ];
  static const List<Color> recyclableGradientColors = [
    Color(0xFF0D47A1),
    Color(0xFF1976D2),
  ];
  static const List<Color> nonBioGradientColors = [
    Color(0xFF7F0000),
    Color(0xFFE53935),
  ];
  static const List<Color> hazardousGradientColors = [
    Color(0xFFBF360C),
    Color(0xFFFF6D00),
  ];

  /// Normalizes any raw category string into one of the four canonical RA 9003 values.
  static String normalizeCategory(String? raw) {
    final cleaned = (raw ?? '').trim().toUpperCase().replaceAll('_', '-');
    if (cleaned == 'NON-BIODEGRADABLE' ||
        cleaned == 'NON BIODEGRADABLE' ||
        cleaned == 'NONBIODEGRADABLE' ||
        cleaned.contains('NON-BIO') ||
        cleaned.contains('NON BIO') ||
        cleaned.contains('RESIDUAL')) {
      return 'NON-BIODEGRADABLE';
    }
    if (cleaned == 'BIODEGRADABLE' ||
        cleaned.contains('ORGANIC') ||
        cleaned.contains('COMPOST')) {
      return 'BIODEGRADABLE';
    }
    if (cleaned == 'RECYCLABLE' || cleaned.contains('RECYCL')) {
      return 'RECYCLABLE';
    }
    if (cleaned == 'HAZARDOUS' ||
        cleaned.contains('TOXIC') ||
        cleaned.contains('SPECIAL') ||
        cleaned.contains('E-WASTE')) {
      return 'HAZARDOUS';
    }
    return 'NON-BIODEGRADABLE';
  }

  static Color getCategoryColor(String? category) {
    switch (category?.toUpperCase()) {
      case 'BIODEGRADABLE':
        return bioColor;
      case 'RECYCLABLE':
        return recyclableColor;
      case 'HAZARDOUS':
        return hazardousColor;
      case 'NON-BIODEGRADABLE':
        return nonBioColor;
      default:
        return onSurfaceVariant;
    }
  }

  static List<Color> getCategoryGradientColors(String? category) {
    switch (category?.toUpperCase()) {
      case 'BIODEGRADABLE':
        return bioGradientColors;
      case 'RECYCLABLE':
        return recyclableGradientColors;
      case 'HAZARDOUS':
        return hazardousGradientColors;
      case 'NON-BIODEGRADABLE':
        return nonBioGradientColors;
      default:
        return [const Color(0xFF40493D), const Color(0xFF606D5C)];
    }
  }

  static IconData getCategoryIcon(String? category) {
    switch (category?.toUpperCase()) {
      case 'BIODEGRADABLE':
        return Icons.compost_rounded;
      case 'RECYCLABLE':
        return Icons.recycling_rounded;
      case 'HAZARDOUS':
        return Icons.warning_amber_rounded;
      case 'NON-BIODEGRADABLE':
        return Icons.delete_forever_rounded;
      default:
        return Icons.delete_outline_rounded;
    }
  }

  static String getCategoryDisplayName(String? category) {
    switch (category?.toUpperCase()) {
      case 'BIODEGRADABLE':
        return 'Biodegradable';
      case 'RECYCLABLE':
        return 'Recyclable';
      case 'HAZARDOUS':
        return 'Hazardous';
      case 'NON-BIODEGRADABLE':
        return 'Non-Biodegradable';
      default:
        return category ?? 'Unknown';
    }
  }

  static const Gradient leafGradient = LinearGradient(
    colors: [Color(0xFF0D631B), Color(0xFF2E7D32)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static final TextStyle headline = GoogleFonts.plusJakartaSans(
    fontWeight: FontWeight.w800,
    letterSpacing: -1.5,
    color: const Color(0xFF1A1C1C),
  );

  static final TextStyle body = GoogleFonts.manrope(
    fontWeight: FontWeight.w500,
    color: const Color(0xFF40493D),
  );
}
