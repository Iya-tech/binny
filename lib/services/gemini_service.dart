import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';

class GeminiService {
  static const Duration _requestTimeout = Duration(seconds: 30);

  // Prefer build-time `--dart-define=GEMINI_API_KEY=...` (recommended for web/release),
  // falling back to local `.env` during development.
  static const String _dartDefineApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
  );

  static String get _apiKey {
    if (_dartDefineApiKey.isNotEmpty) {
      return _dartDefineApiKey;
    }
    if (dotenv.isInitialized) {
      return dotenv.env['GEMINI_API_KEY'] ?? '';
    }
    return '';
  }

  /// Detects common image MIME types from magic bytes.
  static String detectMimeType(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  /// Normalizes any Gemini category string into one of the four canonical RA 9003 values.
  static String normalizeCategory(String? raw) {
    final cleaned = (raw ?? '').trim().toUpperCase().replaceAll('_', '-');
    if (cleaned == 'BIODEGRADABLE' ||
        cleaned.contains('ORGANIC') ||
        cleaned.contains('COMPOST')) {
      return 'BIODEGRADABLE';
    }
    if (cleaned == 'NON-BIODEGRADABLE' ||
        cleaned == 'NON BIODEGRADABLE' ||
        cleaned == 'NONBIODEGRADABLE' ||
        cleaned.contains('RESIDUAL')) {
      return 'NON-BIODEGRADABLE';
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

  /// Extracts a JSON object cleanly even if wrapped in markdown code fences or extra prose.
  static Map<String, dynamic> parseJsonResponse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw Exception('Empty response from Gemini.');
    }

    String candidate = trimmed;
    final fenceMatch = RegExp(
      r'```(?:json)?\s*([\s\S]*?)\s*```',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (fenceMatch != null && fenceMatch.group(1) != null) {
      candidate = fenceMatch.group(1)!.trim();
    } else {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start != -1 && end > start) {
        candidate = trimmed.substring(start, end + 1);
      }
    }

    final decoded = jsonDecode(candidate);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid JSON format from Gemini.');
    }
    return decoded;
  }

  static Future<ScanResult?> classifyWaste(Uint8List imageBytes) async {
    if (imageBytes.isEmpty) {
      throw Exception('Invalid empty image data.');
    }
    if (_apiKey.isEmpty) {
      throw Exception('Missing Gemini API Key. Please add it to .env');
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.1,
        ),
        systemInstruction: Content.system(
          'You are a fast, precise waste classification engine. '
          'Do not explain your reasoning. Only output valid JSON.',
        ),
      );

      final String mimeType = detectMimeType(imageBytes);

      final prompt = TextPart('''
You are an expert waste sorting assistant for the Philippines, trained to help everyday people dispose of their trash correctly.

CRITICAL INSTRUCTION: ONLY FOCUS ON WASTE.
If the image does not clearly contain a physical object that is considered waste or an item that needs disposal (for example: if it is a person's face, a hand gesture or body part, an animal, a digital screenshot, an inappropriate/weird image, a blurry photo, an empty room, a wall, or if the view is blocked), you MUST reject it by responding with ONLY this exact JSON:
{"error": "OUT_OF_SCOPE"}

If the image has a messy background or multiple objects, prioritize the single object closest to the center of the image. Ignore background clutter.

Otherwise, if it IS a valid waste item, classify it into ONE of the following categories:
- BIODEGRADABLE
- NON-BIODEGRADABLE
- RECYCLABLE
- HAZARDOUS

Important Requirements for your response:
1. All tips and steps MUST be written in very simple, easy-to-understand everyday language (avoid complex jargon).
2. The tips MUST directly match the detected waste category and the specific item shown.

Respond strictly in this JSON format:
{
  "name": "Name of the item (e.g. Plastic Bottle, Banana Peel)",
  "category": "The exact category name from the list above",
  "description": "A short 1-sentence simple tip on how to properly dispose of this item.",
  "preparationSteps": ["Simple step 1 to prepare it for disposal", "Simple step 2"],
  "secondaryTips": [
    {"title": "Environmental Impact", "description": "A very simple sentence about why disposing this properly helps the earth."},
    {"title": "RA 9003 Reference", "description": "A brief, easy-to-understand reference to Republic Act 9003 regarding this specific waste type."}
  ]
}
''');

      final imageParts = [DataPart(mimeType, imageBytes)];

      final response = await model
          .generateContent([
            Content.multi([prompt, ...imageParts]),
          ])
          .timeout(_requestTimeout);

      final rawText = response.text;
      if (rawText == null || rawText.trim().isEmpty) {
        throw Exception('Empty response from Gemini.');
      }

      final jsonMap = parseJsonResponse(rawText);

      if (jsonMap['error']?.toString().toUpperCase() == 'OUT_OF_SCOPE') {
        throw Exception('OUT_OF_SCOPE');
      }

      final category = normalizeCategory(jsonMap['category']?.toString());

      final rawName = jsonMap['name']?.toString().trim() ?? '';
      final name = rawName.isEmpty ? 'Unknown Waste Item' : rawName;

      final rawDesc = jsonMap['description']?.toString().trim() ?? '';
      final description = rawDesc.isEmpty
          ? 'Dispose of this item in the proper ${AppTheme.getCategoryDisplayName(category).toLowerCase()} bin.'
          : rawDesc;

      final rawPrepSteps = jsonMap['preparationSteps'];
      final List<String> prepStepsList = rawPrepSteps is List
          ? rawPrepSteps
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList()
          : [];

      final rawSecTips = jsonMap['secondaryTips'];
      final List<Map<String, String>> secTipsList = rawSecTips is List
          ? rawSecTips
                .map<Map<String, String>>((e) {
                  if (e is Map) {
                    return {
                      'title': e['title']?.toString().trim() ?? 'Tip',
                      'description': e['description']?.toString().trim() ?? '',
                    };
                  }
                  return {'title': 'General Tip', 'description': e.toString().trim()};
                })
                .where((tip) => (tip['description'] ?? '').isNotEmpty)
                .toList()
          : [];

      return ScanResult(
        name: name,
        category: category,
        description: description,
        icon: AppTheme.getCategoryIcon(category),
        categoryColor: AppTheme.getCategoryColor(category),
        tip: description,
        preparationSteps: prepStepsList,
        secondaryTips: secTipsList,
      );
    } catch (e) {
      debugPrint('Gemini Classification Error: $e');
      rethrow;
    }
  }
}
