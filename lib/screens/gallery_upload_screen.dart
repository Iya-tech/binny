import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_layout.dart';

class GalleryUploadScreen extends StatefulWidget {
  final XFile initialImage;
  const GalleryUploadScreen({super.key, required this.initialImage});

  @override
  State<GalleryUploadScreen> createState() => _GalleryUploadScreenState();
}

class _GalleryUploadScreenState extends State<GalleryUploadScreen> {
  late XFile _selectedImage;
  final ImagePicker _picker = ImagePicker();
  String _fileSize = '—';
  Uint8List? _imageBytes;
  bool _isLoadingPreview = true;
  int _loadRequestId = 0;

  @override
  void initState() {
    super.initState();
    _selectedImage = widget.initialImage;
    _loadImagePreviewAndSize();
  }

  Future<void> _loadImagePreviewAndSize() async {
    final requestId = ++_loadRequestId;
    if (mounted) {
      setState(() => _isLoadingPreview = true);
    }
    try {
      final bytes = await _selectedImage.readAsBytes();
      if (!mounted || requestId != _loadRequestId) return;
      final int byteLen = bytes.length;
      final String formattedSize;
      if (byteLen < 1024 * 1024) {
        formattedSize = "${(byteLen / 1024).toStringAsFixed(0)} KB";
      } else {
        formattedSize = "${(byteLen / (1024 * 1024)).toStringAsFixed(1)} MB";
      }
      setState(() {
        _imageBytes = bytes;
        _fileSize = formattedSize;
        _isLoadingPreview = false;
      });
    } catch (e) {
      debugPrint('Error loading gallery image preview: $e');
      if (!mounted || requestId != _loadRequestId) return;
      setState(() {
        _imageBytes = null;
        _isLoadingPreview = false;
      });
    }
  }

  Future<void> _changePhoto() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        if (!mounted) return;
        setState(() {
          _selectedImage = image;
        });
        _loadImagePreviewAndSize();
      }
    } catch (e) {
      debugPrint('Error replacing photo: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not open photo library. Please try again.',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppTheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _cropPhoto() async {
    if (kIsWeb) return;
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: _selectedImage.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Image',
            toolbarColor: AppTheme.primary,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: false,
          ),
          IOSUiSettings(title: 'Crop Image'),
        ],
      );
      if (croppedFile != null) {
        if (!mounted) return;
        setState(() {
          _selectedImage = XFile(croppedFile.path);
        });
        _loadImagePreviewAndSize();
      }
    } catch (e) {
      debugPrint('Crop photo error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to crop this image. You can still classify it as-is.',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppTheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // ── Decorative Leaf Gradient ──
          Positioned(
            top: -40,
            right: -80,
            child: Opacity(
              opacity: 0.05,
              child: Transform.rotate(
                angle: 0.8,
                child: const Icon(
                  Icons.eco,
                  size: 320,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -80,
            child: Opacity(
              opacity: 0.03,
              child: Transform.rotate(
                angle: -0.4,
                child: const Icon(
                  Icons.eco,
                  size: 260,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),

          // ── Scrollable Layout Canvas ──
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              child: BinnyResponsiveBody(
                maxWidth: 520,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Floating Header ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Tooltip(
                          message: 'Back',
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Material(
                                color: Colors.white.withValues(alpha: 0.85),
                                child: InkWell(
                                  onTap: () => Navigator.pop(context),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppTheme.outlineVariant
                                            .withValues(alpha: 0.25),
                                        width: 1,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_back_rounded,
                                      color: AppTheme.primary,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Upload from Gallery',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.onSurface,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 44), // Alignment balance
                      ],
                    ),

                    const SizedBox(height: 36),

                    // ── Action-Oriented Catchy Title ──
                    RichText(
                      text: TextSpan(
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 32,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.onSurface,
                          letterSpacing: -0.5,
                        ),
                        children: [
                          const TextSpan(text: "Let's get your "),
                          TextSpan(
                            text: "sorting",
                            style: TextStyle(
                              color: AppTheme.primary,
                              shadows: [
                                Shadow(
                                  color: AppTheme.primary.withValues(
                                    alpha: 0.15,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                          const TextSpan(text: " right."),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Ensure your image is clear and centered so Binny\'s neural network can analyze and classify it accurately.',
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        color: AppTheme.onSurfaceVariant,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 32),

                    AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: AppTheme.outlineVariant.withValues(
                              alpha: 0.15,
                            ),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.02),
                              blurRadius: 40,
                              spreadRadius: -4,
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // ── Selected Image (bytes work reliably across Android content:// URIs & Web) ──
                            if (_isLoadingPreview)
                              const Center(
                                child: CircularProgressIndicator(
                                  color: AppTheme.primary,
                                ),
                              )
                            else if (_imageBytes != null)
                              Image.memory(
                                _imageBytes!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 48,
                                    color: AppTheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else
                              const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 48,
                                  color: AppTheme.onSurfaceVariant,
                                ),
                              ),

                            // ── Soft Bottom Vignette Overlay ──
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.black.withValues(alpha: 0.6),
                                      Colors.transparent,
                                      Colors.transparent,
                                    ],
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                  ),
                                ),
                              ),
                            ),

                            // ── Status Overlay Tags ──
                            Positioned(
                              bottom: 16,
                              left: 16,
                              right: 16,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 12,
                                    sigmaY: 12,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.75,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.25,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Status Dot Indicator
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary.withValues(
                                              alpha: 0.15,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppTheme.primary,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _selectedImage.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppTheme.onSurface,
                                                      letterSpacing: -0.2,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Size: $_fileSize',
                                                style: GoogleFonts.manrope(
                                                  fontSize: 11,
                                                  color:
                                                      AppTheme.onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            'READY',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),

                    // ── Actions Dashboard ──
                    Column(
                      children: [
                        _buildActionButton(
                          label: 'Classify Waste Now',
                          icon: Icons.auto_awesome_rounded,
                          isPrimary: true,
                          onPressed: () {
                            Navigator.pop(context, _selectedImage);
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            if (!kIsWeb) ...[
                              Expanded(
                                child: _buildActionButton(
                                  label: 'Crop Image',
                                  icon: Icons.crop_rounded,
                                  isPrimary: false,
                                  onPressed: _cropPhoto,
                                ),
                              ),
                              const SizedBox(width: 16),
                            ],
                            Expanded(
                              child: _buildActionButton(
                                label: 'Replace Photo',
                                icon: Icons.sync_rounded,
                                isPrimary: false,
                                onPressed: _changePhoto,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
      decoration: BoxDecoration(
        gradient: isPrimary ? AppTheme.leafGradient : null,
        color: isPrimary ? null : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: isPrimary
            ? null
            : Border.all(
                color: AppTheme.primary.withValues(alpha: 0.25),
                width: 1.5,
              ),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.20),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: isPrimary ? Colors.white : AppTheme.primary,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      color: isPrimary ? Colors.white : AppTheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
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
}
