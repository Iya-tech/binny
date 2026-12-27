import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:ui';
import '../theme/app_theme.dart';
import '../widgets/responsive_layout.dart';

class GalleryErrorScreen extends StatefulWidget {
  final XFile invalidImage;
  final String errorType; // e.g., "CLARITY FAILED" or "FORMAT UNSUPPORTED"

  const GalleryErrorScreen({
    super.key,
    required this.invalidImage,
    this.errorType = "CLARITY FAILED",
  });

  @override
  State<GalleryErrorScreen> createState() => _GalleryErrorScreenState();
}

class _GalleryErrorScreenState extends State<GalleryErrorScreen> {
  Uint8List? _imageBytes;
  bool _isLoadingImage = true;

  @override
  void initState() {
    super.initState();
    _loadImageBytes();
  }

  Future<void> _loadImageBytes() async {
    try {
      final bytes = await widget.invalidImage.readAsBytes();
      if (mounted) {
        setState(() {
          _imageBytes = bytes;
          _isLoadingImage = false;
        });
      }
    } catch (e) {
      debugPrint('Error reading invalid image bytes: $e');
      if (mounted) {
        setState(() {
          _isLoadingImage = false;
        });
      }
    }
  }

  String get _errorHeadline {
    switch (widget.errorType) {
      case 'OUT OF SCOPE':
        return 'No Waste Detected';
      case 'FORMAT UNSUPPORTED':
        return 'Unsupported Format';
      default:
        return 'Image Too Blurry';
    }
  }

  String get _errorBody {
    switch (widget.errorType) {
      case 'OUT OF SCOPE':
        return 'We couldn\'t detect any waste item in this photo. Please make sure the item is clearly visible and centered.';
      case 'FORMAT UNSUPPORTED':
        return 'This file type is not supported. Please upload a JPG, PNG, or WEBP photo instead.';
      default:
        return 'Your photo looks too blurry for accurate classification. Try holding steady with better lighting.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(
            left: 24,
            right: 24,
            top: 16,
            bottom: 32,
          ),
          child: BinnyResponsiveBody(
            maxWidth: 460,
            child: Column(
              children: [
                // Top exit button
                Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: 'Back',
                    child: Material(
                      color: AppTheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(context),
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Error Content Canvas
                _buildErrorCard(),

                const SizedBox(height: 24),

                // Error Messaging
                Text(
                  _errorHeadline,
                  textAlign: TextAlign.center,
                  style: AppTheme.headline.copyWith(
                    fontSize: 30,
                    color: AppTheme.error,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    _errorBody,
                    textAlign: TextAlign.center,
                    style: AppTheme.body.copyWith(
                      fontSize: 15,
                      height: 1.5,
                      color: AppTheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Action Cluster
                _buildActionButton(
                  label: 'Retake Photo',
                  icon: Icons.photo_camera_rounded,
                  isPrimary: true,
                  onPressed: () {
                    Navigator.pop(context, "retake");
                  },
                ),
                const SizedBox(height: 16),
                _buildActionButton(
                  label: 'Upload Different Photo',
                  icon: Icons.upload_file_rounded,
                  isPrimary: false,
                  onPressed: () {
                    Navigator.pop(context, "repick");
                  },
                ),

                const SizedBox(height: 24),

                // Guidance Bento Section
                Row(
                  children: [
                    Expanded(
                      child: _buildBentoItem(
                        icon: Icons.light_mode_rounded,
                        label: 'Good Lighting',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildBentoItem(
                        icon: Icons.center_focus_strong_rounded,
                        label: 'Steady Focus',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Blurred visual treatment to signal image quality issue to the user
              Opacity(
                opacity: 0.6,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Transform.scale(
                    scale: 1.05,
                    child: _buildPreviewImage(),
                  ),
                ),
              ),

              // Error Overlay Interface (bg-error/10)
              Container(
                color: AppTheme.error.withValues(alpha: 0.1),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.error,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.onSurface.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(
                            999,
                          ), // rounded-full
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_off_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.errorType == "OUT OF SCOPE"
                                  ? "UNRECOGNIZED"
                                  : widget.errorType,
                              style: GoogleFonts.manrope(
                                color: Colors.white,
                                fontSize: 14, // adjusted to match text-sm
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5, // tracking-wide
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Leaf Motif
              Positioned(
                bottom: 16,
                right: 16,
                child: Opacity(
                  opacity: 0.1,
                  child: const Icon(
                    Icons.eco_rounded,
                    size: 60,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewImage() {
    if (_isLoadingImage) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }
    if (_imageBytes == null) {
      return Container(
        color: AppTheme.surfaceContainerLow,
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: AppTheme.onSurfaceVariant,
            size: 64,
          ),
        ),
      );
    }
    return Image.memory(
      _imageBytes!,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        color: AppTheme.surfaceContainerLow,
        child: const Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: AppTheme.onSurfaceVariant,
            size: 64,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required bool isPrimary,
    required VoidCallback onPressed,
  }) {
    return Container(
      height: 56,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isPrimary ? AppTheme.leafGradient : null,
        color: isPrimary ? null : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: isPrimary
            ? null
            : Border.all(
                color: AppTheme.primary.withValues(alpha: 0.4),
                width: 1.5,
              ),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: isPrimary ? Colors.white : AppTheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      color: isPrimary ? Colors.white : AppTheme.primary,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBentoItem({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppTheme.onSecondaryContainer, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            label.toUpperCase(),
            style: GoogleFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppTheme.onSurfaceVariant,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
