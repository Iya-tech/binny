// dart:io no longer needed — bytes are passed in directly via XFile.readAsBytes()
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';

class GeminiService {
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

  static String _detectMimeType(Uint8List bytes) {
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
    // Default to JPEG for camera captures and most gallery images
    return 'image/jpeg';
  }

  static Future<ScanResult?> classifyWaste(Uint8List imageBytes) async {
    if (_apiKey.isEmpty) {
      throw Exception('Missing Gemini API Key. Please add it to .env');
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.1, // Low temperature for consistent classification
        ),
        // System instruction speeds up response by steering away from
        // lengthy thinking mode — classification does not need step-by-step
        // reasoning, which adds 5-15s of unnecessary latency.
        systemInstruction: Content.system(
          'You are a fast, precise waste classification engine. '
          'Do not explain your reasoning. Only output valid JSON.',
        ),
      );

      // Detect actual MIME type from magic bytes — never assume JPEG
      // (PNG gallery picks would fail if misidentified).
      final String mimeType = _detectMimeType(imageBytes);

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

      final response = await model.generateContent([
        Content.multi([prompt, ...imageParts]),
      ]);

      if (response.text == null) {
        throw Exception("Empty response from Gemini.");
      }

      // Safe JSON Sanitizer: strips any markdown code blocks if present
      String cleanJsonText = response.text!.trim();
      if (cleanJsonText.startsWith('```')) {
        final lines = cleanJsonText.split('\n');
        if (lines.first.startsWith('```')) {
          lines.removeAt(0);
        }
        if (lines.isNotEmpty && lines.last.startsWith('```')) {
          lines.removeLast();
        }
        cleanJsonText = lines.join('\n').trim();
      }

      final decoded = jsonDecode(cleanJsonText);
      if (decoded is! Map<String, dynamic>) {
        throw Exception("Invalid JSON format from Gemini");
      }
      final jsonMap = decoded;

      if (jsonMap.containsKey('error') && jsonMap['error'] == 'OUT_OF_SCOPE') {
        throw Exception("OUT_OF_SCOPE");
      }

      final category =
          jsonMap['category']?.toString().toUpperCase() ?? 'NON-BIODEGRADABLE';

      final rawPrepSteps = jsonMap['preparationSteps'];
      final List<String> prepStepsList = rawPrepSteps is List
          ? rawPrepSteps.map((e) => e.toString()).toList()
          : [];

      final rawSecTips = jsonMap['secondaryTips'];
      final List<Map<String, String>> secTipsList = rawSecTips is List
          ? rawSecTips.map((e) {
              if (e is Map) {
                return {
                  "title": e['title']?.toString() ?? "",
                  "description": e['description']?.toString() ?? "",
                };
              }
              return {"title": "General Tip", "description": e.toString()};
            }).toList()
          : [];

      return ScanResult(
        name: jsonMap['name']?.toString() ?? 'Unknown Object',
        category: category,
        description:
            jsonMap['description']?.toString() ?? 'Dispose of properly.',
        icon: AppTheme.getCategoryIcon(category),
        categoryColor: AppTheme.getCategoryColor(category),
        tip: jsonMap['description']?.toString(),
        preparationSteps: prepStepsList,
        secondaryTips: secTipsList,
      );
    } catch (e) {
      debugPrint("Gemini Classification Error: $e");
      rethrow;
    }
  }
}
