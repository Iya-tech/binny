import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class ImageUtils {
  static Future<bool> isImageBlurry(String imagePath) async {
    if (kIsWeb) return false;
    return await compute(_calculateBlurriness, imagePath);
  }

  static bool _calculateBlurriness(String imagePath) {
    try {
      final File file = File(imagePath);
      final bytes = file.readAsBytesSync();

      img.Image? decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) {
        return true;
      }

      if (decodedImage.width > 500 || decodedImage.height > 500) {
        final bool isWidthLarger = decodedImage.width > decodedImage.height;
        decodedImage = img.copyResize(
          decodedImage,
          width: isWidthLarger ? 500 : null,
          height: isWidthLarger ? null : 500,
        );
      }

      final grayscaleImage = img.grayscale(decodedImage);

      final width = grayscaleImage.width;
      final height = grayscaleImage.height;

      final List<int> laplacianValues = [];
      double sum = 0;

      for (int y = 1; y < height - 1; y++) {
        for (int x = 1; x < width - 1; x++) {
          final top = grayscaleImage.getPixel(x, y - 1).r;
          final bottom = grayscaleImage.getPixel(x, y + 1).r;
          final left = grayscaleImage.getPixel(x - 1, y).r;
          final right = grayscaleImage.getPixel(x + 1, y).r;
          final center = grayscaleImage.getPixel(x, y).r;

          final value = top + bottom + left + right - (4 * center);
          laplacianValues.add(value.toInt());
          sum += value;
        }
      }

      if (laplacianValues.isEmpty) {
        return true;
      }

      final mean = sum / laplacianValues.length;
      double variance = 0;
      for (final value in laplacianValues) {
        variance += pow(value - mean, 2);
      }
      variance /= laplacianValues.length;

      return variance < 100;
    } catch (e) {
      debugPrint('Blur calculation error: $e');
      return false;
    }
  }

  /// Cleans up previous temporary watermark files so temp storage never grows unbounded.
  static void _cleanupOldTempWatermarks() {
    try {
      final tempDir = Directory.systemTemp;
      for (final entity in tempDir.listSync()) {
        if (entity is File && entity.path.contains('binny_share_')) {
          try {
            entity.deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Transliterates common non-ASCII glyphs and truncates to fit BitmapFont width.
  static String _sanitizeForBitmapFont(String input, int maxChars) {
    final cleaned = input
        .replaceAll('ñ', 'n')
        .replaceAll('Ñ', 'N')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '')
        .trim();
    if (cleaned.length <= maxChars) return cleaned;
    return '${cleaned.substring(0, max(1, maxChars - 3))}...';
  }

  static Future<String?> addBinnyWatermark({
    required String originalPath,
    required String itemName,
    required String category,
  }) async {
    if (kIsWeb) return null;
    try {
      final File file = File(originalPath);
      if (!file.existsSync()) return null;

      return await compute(_applyWatermark, {
        'path': originalPath,
        'itemName': itemName,
        'category': category,
      });
    } catch (e) {
      debugPrint('Error adding watermark: $e');
      return null;
    }
  }

  static String? _applyWatermark(Map<String, String> params) {
    try {
      final String originalPath = params['path']!;
      final String itemName = params['itemName']!;
      final String category = params['category']!;

      final File file = File(originalPath);
      if (!file.existsSync()) return null;
      final bytes = file.readAsBytesSync();

      final img.Image? decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      // Bake EXIF orientation so portrait photos are never rotated 90 degrees
      final img.Image originalImage = img.bakeOrientation(decoded);

      final width = originalImage.width;
      final height = originalImage.height;

      final int bannerHeight = (height * 0.14).toInt().clamp(80, 240);
      final int mainHeight = height + bannerHeight;

      final img.Image finalCanvas = img.Image(width: width, height: mainHeight);
      img.compositeImage(finalCanvas, originalImage, dstX: 0, dstY: 0);

      final bannerColor = img.ColorRgb8(13, 99, 27);
      img.fillRect(
        finalCanvas,
        x1: 0,
        y1: height,
        x2: width,
        y2: mainHeight,
        color: bannerColor,
      );

      final lineColor = img.ColorRgb8(172, 244, 164);
      img.drawLine(
        finalCanvas,
        x1: 0,
        y1: height,
        x2: width,
        y2: height,
        color: lineColor,
        thickness: (bannerHeight * 0.05).toInt().clamp(2, 6),
      );

      img.BitmapFont fontTitle = img.arial48;
      img.BitmapFont fontSub = img.arial24;
      int charWidthTitle = 26;
      int charWidthSub = 14;
      if (width < 700) {
        fontTitle = img.arial24;
        fontSub = img.arial14;
        charWidthTitle = 14;
        charWidthSub = 8;
      }

      final int padX = (width * 0.05).toInt().clamp(16, 64);
      final int availableWidth = max(120, width - (padX * 2));
      final int padYTop = height + (bannerHeight * 0.20).toInt();
      final int padYBottom = height + (bannerHeight * 0.58).toInt();

      final String titleText = _sanitizeForBitmapFont(
        'BINNY VISION | ${category.toUpperCase()}',
        availableWidth ~/ charWidthTitle,
      );
      final String subText = _sanitizeForBitmapFont(
        '$itemName - Sorted responsibly with #BinnyApp',
        availableWidth ~/ charWidthSub,
      );

      img.drawString(
        finalCanvas,
        titleText,
        font: fontTitle,
        x: padX,
        y: padYTop,
        color: lineColor,
      );

      img.drawString(
        finalCanvas,
        subText,
        font: fontSub,
        x: padX,
        y: padYBottom,
        color: img.ColorRgb8(240, 240, 240),
      );

      _cleanupOldTempWatermarks();

      final tempDir = Directory.systemTemp;
      final String watermarkedPath =
          '${tempDir.path}/binny_share_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final File watermarkedFile = File(watermarkedPath);
      watermarkedFile.writeAsBytesSync(img.encodeJpg(finalCanvas, quality: 90));

      return watermarkedPath;
    } catch (e) {
      return null;
    }
  }
}
