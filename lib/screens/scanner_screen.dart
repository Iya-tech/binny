import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import '../theme/app_theme.dart';
import '../widgets/responsive_layout.dart';
import 'gallery_upload_screen.dart';
import 'gallery_error_screen.dart';
import '../utils/image_utils.dart';
import '../services/history_service.dart';
import '../services/gemini_service.dart';
import 'scan_result_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class ImageProcessParams {
  final Uint8List bytes;
  final bool shouldCrop;

  ImageProcessParams({required this.bytes, required this.shouldCrop});
}

Future<Uint8List> _processAndCompressImage(ImageProcessParams params) async {
  final img.Image? originalImage = img.decodeImage(params.bytes);
  if (originalImage == null) return params.bytes;

  // Bake EXIF orientation first so portrait camera photos are never rotated 90°
  img.Image processed = img.bakeOrientation(originalImage);

  // 1. Crop 75% center-square for camera captures matching the viewfinder
  if (params.shouldCrop) {
    int size = (processed.width < processed.height
        ? processed.width
        : processed.height);
    int cropSize = (size * 0.75).toInt();
    int x = (processed.width - cropSize) ~/ 2;
    int y = (processed.height - cropSize) ~/ 2;
    processed = img.copyCrop(
      processed,
      x: x,
      y: y,
      width: cropSize,
      height: cropSize,
    );
  }

  // 2. Resize maintaining aspect ratio if dimensions exceed 1024px
  if (processed.width > 1024 || processed.height > 1024) {
    if (processed.width > processed.height) {
      processed = img.copyResize(processed, width: 1024);
    } else {
      processed = img.copyResize(processed, height: 1024);
    }
  }

  // 3. Encode to JPEG with 80% quality to compress size while keeping sharp details
  return img.encodeJpg(processed, quality: 80);
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ImagePicker _picker = ImagePicker();
  // Permission states
  bool _hasPermission = false;
  bool _permissionDenied = false;

  // Camera state
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isInitializingCamera = false;
  bool _isSwitchingCamera = false;
  bool _isCapturing = false;

  // Animation state for the scanning line
  late AnimationController _animationController;

  bool _isAnalyzing = false;
  int _activeScanToken = 0;
  int _cameraIndex = 0;
  FlashMode _flashMode = FlashMode.auto;
  XFile? _lastCapturedPhoto;
  Uint8List? _lastCapturedBytes; // cached bytes for safe overlay rendering
  bool _cameraInitializationFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initialize continuous scanning animation
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _checkPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final controller = _cameraController;
      if (controller != null) {
        if (mounted) {
          setState(() => _cameraController = null);
        } else {
          _cameraController = null;
        }
        controller.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_hasPermission) {
        // Re-check permission when returning from OS App Settings
        _checkPermission();
      } else if (_cameraController == null &&
          !_cameraInitializationFailed &&
          !_isInitializingCamera &&
          !_isSwitchingCamera) {
        _initializeCamera();
      }
    }
  }

  void _handleExit() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  void _cancelAnalysis() {
    _activeScanToken++;
    if (mounted) {
      setState(() {
        _isAnalyzing = false;
      });
    }
  }

  Future<void> _checkPermission() async {
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _hasPermission = true;
        });
      }
      _initializeCamera();
      return;
    }

    final status = await Permission.camera.status;
    if (!mounted) return;
    if (status.isGranted) {
      setState(() {
        _hasPermission = true;
        _permissionDenied = false;
      });
      _initializeCamera();
    } else if (status.isPermanentlyDenied) {
      setState(() {
        _permissionDenied = true;
      });
    }
  }

  Future<void> _initializeCamera() async {
    if (_isInitializingCamera) return;
    _isInitializingCamera = true;
    try {
      _cameras = await availableCameras();
      if (!mounted) return;
      if (_cameras != null && _cameras!.isNotEmpty) {
        final safeIndex = _cameraIndex % _cameras!.length;
        final controller = CameraController(
          _cameras![safeIndex],
          ResolutionPreset.high,
          enableAudio: false,
        );
        await controller.initialize();
        if (!mounted) {
          await controller.dispose();
          return;
        }
        // Flash mode is unsupported on front cameras and most webcams:
        // isolate in its own try/catch so initialization never fails.
        try {
          await controller.setFlashMode(_flashMode);
        } catch (flashError) {
          debugPrint('Flash mode unsupported on this camera: $flashError');
        }
        if (!mounted) {
          await controller.dispose();
          return;
        }
        setState(() {
          _cameraController = controller;
          _cameraInitializationFailed = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _cameraInitializationFailed = true;
        });
      }
    } catch (e) {
      debugPrint('Error initializing camera: $e');
      if (!mounted) return;
      setState(() {
        _cameraInitializationFailed = true;
      });
    } finally {
      _isInitializingCamera = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activeScanToken++;
    _animationController.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    FlashMode nextMode;
    if (_flashMode == FlashMode.auto) {
      nextMode = FlashMode.always;
    } else if (_flashMode == FlashMode.always) {
      nextMode = FlashMode.off;
    } else {
      nextMode = FlashMode.auto;
    }

    try {
      await controller.setFlashMode(nextMode);
      if (mounted) setState(() => _flashMode = nextMode);
    } catch (e) {
      debugPrint('Flash error: $e');
    }
  }

  Future<void> _toggleCamera() async {
    if (_isAnalyzing ||
        _isCapturing ||
        _isSwitchingCamera ||
        _cameras == null ||
        _cameras!.length < 2) {
      return;
    }
    _isSwitchingCamera = true;
    try {
      _cameraIndex = (_cameraIndex + 1) % _cameras!.length;
      final oldController = _cameraController;
      if (mounted) {
        setState(() => _cameraController = null);
      } else {
        _cameraController = null;
      }
      await oldController?.dispose();
      await _initializeCamera();
    } finally {
      _isSwitchingCamera = false;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isAnalyzing || _isCapturing) return;
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image == null || !mounted) return;

      final XFile? confirmedImage = await Navigator.push<XFile>(
        context,
        MaterialPageRoute(
          builder: (context) => GalleryUploadScreen(initialImage: image),
        ),
      );

      if (confirmedImage != null && mounted) {
        await _startAnalysis(confirmedImage);
      }
    } catch (e) {
      debugPrint('Gallery pick error: $e');
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _startAnalysis(
    XFile photo, {
    bool isCameraCapture = false,
  }) async {
    // 1. Check Format (JPG, PNG, or WEBP)
    // Use mimeType first (reliable on Web & Android content URIs), fall back to extension.
    final String mimeType = (photo.mimeType ?? '').toLowerCase();
    final String ext = photo.path.split('.').last.toLowerCase();
    final bool hasSupportedMime =
        mimeType.contains('jpeg') ||
        mimeType.contains('jpg') ||
        mimeType.contains('png') ||
        mimeType.contains('webp');
    final bool hasSupportedExt = ['jpg', 'jpeg', 'png', 'webp'].contains(ext);
    final bool isSupported =
        hasSupportedMime ||
        hasSupportedExt ||
        (photo.path.startsWith('blob:') && mimeType.isEmpty);

    if (!isSupported) {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GalleryErrorScreen(
            invalidImage: photo,
            errorType: "FORMAT UNSUPPORTED",
          ),
        ),
      );
      _handleErrorResult(result);
      return;
    }

    // 2. Image Clarity Check (Mathematical Variance of Laplacian)
    // Uses the image package to calculate actual blurriness instead of relying on file size.
    bool isBlurry = false;
    try {
      if (!photo.path.startsWith('blob:')) {
        isBlurry = await ImageUtils.isImageBlurry(photo.path);
      }
    } catch (e) {
      debugPrint(
        "Fail-safe: Blurriness check encountered an error, proceeding anyway: $e",
      );
      isBlurry = false;
    }

    if (isBlurry && mounted) {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GalleryErrorScreen(
            invalidImage: photo,
            errorType: "CLARITY FAILED",
          ),
        ),
      );
      _handleErrorResult(result);
      return;
    }

    if (!mounted) return;

    // 3. Begin Analysis UI with cancellation token
    final int scanToken = ++_activeScanToken;
    setState(() {
      _isAnalyzing = true;
      _lastCapturedPhoto = photo;
      _lastCapturedBytes = null;
    });

    // Step 2: AI classification
    try {
      Uint8List imageBytes = await photo.readAsBytes();
      if (scanToken != _activeScanToken) return;
      if (mounted) setState(() => _lastCapturedBytes = imageBytes);

      // Process, bake orientation, crop (if camera capture), and compress on background isolate
      imageBytes = await compute(
        _processAndCompressImage,
        ImageProcessParams(bytes: imageBytes, shouldCrop: isCameraCapture),
      );
      if (scanToken != _activeScanToken) return;

      final finalResult = await GeminiService.classifyWaste(imageBytes);
      if (scanToken != _activeScanToken) return;

      if (finalResult != null) {
        final String? scanUid = FirebaseAuth.instance.currentUser?.uid;
        String localSafePath = photo.path;

        if (!kIsWeb) {
          try {
            // Save the compressed & EXIF-baked bytes directly instead of copying raw multi-MB photo
            final appDir = await getApplicationDocumentsDirectory();
            final String fileName =
                'binny_scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final File permanentImage = File('${appDir.path}/$fileName');
            await permanentImage.writeAsBytes(imageBytes, flush: true);
            if (scanToken != _activeScanToken) {
              try {
                if (await permanentImage.exists()) {
                  await permanentImage.delete();
                }
              } catch (_) {}
              return;
            }
            localSafePath = permanentImage.path;
          } catch (e) {
            debugPrint('Failed to save compressed scan permanently: $e');
          }
        }
        if (scanToken != _activeScanToken) return;

        final newHistoryItem = HistoryItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: finalResult.name,
          category: finalResult.category,
          description: finalResult.description,
          imagePath: localSafePath,
          timestamp: DateTime.now(),
          preparationSteps: finalResult.preparationSteps,
          secondaryTips: finalResult.secondaryTips,
        );

        await HistoryService.addHistoryItem(newHistoryItem, uid: scanUid);

        // Background upload to Firebase Storage.
        // On Web, update HistoryItem.imagePath to the permanent download URL so
        // thumbnails survive page reloads (blob: URLs expire).
        // On mobile, retain the small local compressed JPEG so ScanResultScreen,
        // offline History, and watermarked sharing never race against deletion.
        try {
          if (scanUid != null && scanUid.isNotEmpty) {
            final storageRef = FirebaseStorage.instance.ref().child(
              'scans/$scanUid/${newHistoryItem.id}.jpg',
            );
            storageRef
                .putData(
                  imageBytes,
                  SettableMetadata(contentType: 'image/jpeg'),
                )
                .then((uploadTask) async {
                  if (!kIsWeb) return;
                  try {
                    final String downloadUrl = await uploadTask.ref
                        .getDownloadURL();
                    final updatedItem = HistoryItem(
                      id: newHistoryItem.id,
                      name: newHistoryItem.name,
                      category: newHistoryItem.category,
                      description: newHistoryItem.description,
                      imagePath: downloadUrl,
                      timestamp: newHistoryItem.timestamp,
                      preparationSteps: newHistoryItem.preparationSteps,
                      secondaryTips: newHistoryItem.secondaryTips,
                    );
                    await HistoryService.updateHistoryItem(
                      updatedItem,
                      uid: scanUid,
                    );
                  } catch (e) {
                    debugPrint('Failed to get download URL: $e');
                  }
                })
                .catchError((e) {
                  debugPrint('Firebase upload silent error: $e');
                  return null;
                });
          }
        } catch (uploadError) {
          debugPrint('Failed to start Firebase Storage upload: $uploadError');
        }

        if (mounted && scanToken == _activeScanToken) {
          setState(() {
            _isAnalyzing = false;
          });

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ScanResultScreen(
                result: finalResult,
                photo: XFile(localSafePath),
                historyItem: newHistoryItem,
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (scanToken != _activeScanToken) return;
      if (mounted) {
        setState(() => _isAnalyzing = false);
        final String errStr = e.toString();

        if (errStr.contains("OUT_OF_SCOPE")) {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => GalleryErrorScreen(
                invalidImage: photo,
                errorType: "OUT OF SCOPE",
              ),
            ),
          );
          _handleErrorResult(result);
        } else {
          debugPrint('Classification error: $e');

          String friendlyMessage =
              'Unable to classify image. Please ensure the waste item is clearly visible and try again.';
          IconData errorIcon = Icons.error_outline_rounded;

          final String errLower = errStr.toLowerCase();

          if (e is TimeoutException || errStr.contains("TimeoutException")) {
            friendlyMessage =
                'Analysis timed out. Please check your internet connection and try again.';
            errorIcon = Icons.timer_off_rounded;
          } else if (errStr.contains("Missing Gemini API Key")) {
            friendlyMessage =
                'API Key is missing or unconfigured. Please add GEMINI_API_KEY to your .env file.';
            errorIcon = Icons.vpn_key_off_rounded;
          } else if (errLower.contains("api_key_invalid") ||
              errLower.contains("403") ||
              errLower.contains("unauthorized")) {
            friendlyMessage =
                'The Gemini API Key provided is invalid or inactive. Please verify it in your AI Studio dashboard.';
            errorIcon = Icons.lock_outline_rounded;
          } else if (errLower.contains("quota") ||
              errLower.contains("429") ||
              errLower.contains("resource_exhausted")) {
            friendlyMessage =
                'Gemini rate limit exceeded. Please wait a moment and try again.';
            errorIcon = Icons.speed_rounded;
          } else if (errLower.contains("socketexception") ||
              errLower.contains("network") ||
              errLower.contains("failed host lookup") ||
              errLower.contains("failed to fetch")) {
            friendlyMessage =
                'Network connection error. Please verify your internet connection and try again.';
            errorIcon = Icons.cloud_off_rounded;
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(errorIcon, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      friendlyMessage,
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
              backgroundColor: AppTheme.error,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
            ),
          );
        }
      }
    }
  }

  void _handleErrorResult(dynamic result) {
    if (!mounted) return;
    if (result == "repick") {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _pickFromGallery();
      });
    } else if (result == "retake") {
      // User is already on ScannerScreen, so just clear any states
      setState(() {
        _isAnalyzing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasPermission) {
      return Stack(
        children: [
          _buildPermissionScreen(),
          if (_isAnalyzing) _buildAnalysisOverlay(),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.black, // Dark mode to emphasize camera feed
      body: Stack(
        children: [
          // Live camera preview (or an unavailable error state if hardware is absent)
          _buildCameraPlaceholder(),

          // Animated Scanning Viewfinder (only when live camera is ready)
          if (!_cameraInitializationFailed &&
              _cameraController != null &&
              _cameraController!.value.isInitialized)
            _buildViewfinder(),

          // Pre-scan tip (notch-safe & wraps cleanly on small screens)
          if (!_isAnalyzing &&
              !_cameraInitializationFailed &&
              _cameraController != null &&
              _cameraController!.value.isInitialized)
            Positioned(
              top: MediaQuery.of(context).padding.top + 84,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Center item in frame. Avoid messy backgrounds.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),

          // Contextual Controls (Close, Flash)
          _buildTopControls(),

          // Real-time AI Analysis Feedback (Now a full screen overlay)
          if (_isAnalyzing) _buildAnalysisOverlay(),

          // Primary Navigation & Capture Controls
          if (!_isAnalyzing) _buildBottomControls(),
        ],
      ),
    );
  }

  Widget _buildPermissionScreen() {
    return Scaffold(
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
          onPressed: _handleExit,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: BinnyResponsiveBody(
              maxWidth: 460,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 144,
                          height: 144,
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.03),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.06),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            color: AppTheme.primary,
                            size: 40,
                          ),
                        ),
                        // Leaf Pin Badge
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Transform.rotate(
                            angle: 0.2,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: AppTheme.leafGradient,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.eco,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),
                    // Editorial Content
                    Text(
                      _permissionDenied
                          ? 'Camera Access Denied'
                          : 'Camera Access',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _permissionDenied
                          ? 'We need camera access to scan and classify your waste. Please enable it in your phone settings.'
                          : 'To identify recyclables and help you sort waste efficiently, Binny uses AI to analyze your camera feed in real-time.',
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        color: AppTheme.onSurfaceVariant,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    if (!_permissionDenied) ...[
                      const SizedBox(height: 28),
                      // Action Grid / grid Details
                      _buildFeatureRow(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Smart Classification',
                        description:
                            'Instant recognition of plastic, paper, and glass.',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureRow(
                        icon: Icons.security_rounded,
                        title: 'Privacy First',
                        description:
                            'Photos are securely analyzed by AI and kept only in your private history.',
                      ),
                    ],

                    const SizedBox(height: 32),
                    // Buttons Section
                    if (!_permissionDenied) ...[
                      GestureDetector(
                        onTap: () async {
                          final status = await Permission.camera.request();
                          if (!mounted) return;
                          if (status.isGranted) {
                            setState(() => _hasPermission = true);
                            _initializeCamera();
                          } else if (status.isPermanentlyDenied) {
                            setState(() => _permissionDenied = true);
                          }
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            gradient: AppTheme.leafGradient,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.20),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              'Allow Camera',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_permissionDenied) ...[
                      GestureDetector(
                        onTap: () {
                          openAppSettings();
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            gradient: AppTheme.leafGradient,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.20),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              'Open Settings',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Always allow scanning from the gallery even without camera permission
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: () async {
                          await _pickFromGallery();
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.primary.withValues(alpha: 0.30),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.photo_library_rounded,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Upload from Gallery Instead',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppTheme.primary, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    color: AppTheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPlaceholder() {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      if (_cameraInitializationFailed) {
        return Container(
          color: Colors.black,
          width: double.infinity,
          height: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.videocam_off_rounded,
                  color: AppTheme.error,
                  size: 40,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'CAMERA UNAVAILABLE',
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.error,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'No camera hardware detected. You can still scan waste by uploading a photo from your library.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _pickFromGallery,
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: Text(
                  'Upload from Gallery',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }
    final previewSize = _cameraController!.value.previewSize;
    if (previewSize == null) {
      return Center(child: CameraPreview(_cameraController!));
    }
    final bool isPortraitMobile =
        !kIsWeb && MediaQuery.of(context).orientation == Orientation.portrait;
    return ClipRect(
      child: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: isPortraitMobile ? previewSize.height : previewSize.width,
            height: isPortraitMobile ? previewSize.width : previewSize.height,
            child: CameraPreview(_cameraController!),
          ),
        ),
      ),
    );
  }

  Widget _buildViewfinder() {
    return Center(
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.5 + 0.5 * _animationController.value,
                ),
                width: 3,
              ),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Stack(
              children: [
                // Horizontal Scanning Beam
                Positioned(
                  top: 250 * _animationController.value,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.8),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                      ],
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopControls() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Tooltip(
              message: 'Back',
              child: Material(
                color: Colors.white.withValues(alpha: 0.14),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _handleExit,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                ),
              ),
            ),
            Tooltip(
              message: 'Toggle flash',
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _toggleFlash,
                  child: _buildFlashBadge(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlashBadge() {
    IconData icon = Icons.flash_auto;
    String label = 'AUTO';

    if (_flashMode == FlashMode.always) {
      icon = Icons.flash_on;
      label = 'ON';
    } else if (_flashMode == FlashMode.off) {
      icon = Icons.flash_off;
      label = 'OFF';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisOverlay() {
    final double previewWidth = (MediaQuery.of(context).size.width * 0.85)
        .clamp(220.0, 340.0);

    return Positioned.fill(
      child: Material(
        color: AppTheme.surface,
        child: Stack(
          children: [
            // ── Scrollable Content ──
            SafeArea(
              child: SingleChildScrollView(
                child: BinnyResponsiveBody(
                  maxWidth: 480,
                  child: Column(
                    children: [
                      const SizedBox(height: 36),
                      if (_lastCapturedPhoto != null)
                        Container(
                          width: previewWidth,
                          height: previewWidth * (4 / 3),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(40),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 32,
                                offset: const Offset(0, 16),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // The Photo with effects — use memory bytes to handle
                              // Android gallery content:// URIs that File() can't open
                              Opacity(
                                opacity: 0.6,
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 10,
                                    sigmaY: 10,
                                  ),
                                  child: Transform.scale(
                                    scale: 1.1,
                                    child: _lastCapturedBytes != null
                                        ? Image.memory(
                                            _lastCapturedBytes!,
                                            fit: BoxFit.cover,
                                          )
                                        : kIsWeb
                                        ? Image.network(
                                            _lastCapturedPhoto!.path,
                                            fit: BoxFit.cover,
                                          )
                                        : Image.file(
                                            File(_lastCapturedPhoto!.path),
                                            fit: BoxFit.cover,
                                          ),
                                  ),
                                ),
                              ),

                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _buildAnalysisScannerMotif(),
                                    const SizedBox(height: 32),
                                    _buildStatusTag(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 48),

                      // ── Descriptive Content ──
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: [
                            Text(
                              'Analyzing your waste...',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.onSurface,
                                letterSpacing: -0.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Identifying materials with AI to find the right bin for you.',
                              style: GoogleFonts.manrope(
                                fontSize: 18,
                                color: AppTheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),

                      // ── Progress & Timer ──
                      _buildAnalysisProgressBar(),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.schedule,
                            color: AppTheme.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Usually takes a few seconds',
                            style: GoogleFonts.manrope(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 48),

                      // ── AI Details Card (grid) ──
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: _buildAnalysisBentoCard(),
                      ),
                      const SizedBox(height: 24),
                      TextButton.icon(
                        onPressed: _cancelAnalysis,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: Text(
                          'Cancel Analysis',
                          style: GoogleFonts.manrope(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.onSurfaceVariant,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32), // Bottom padding
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalysisScannerMotif() {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Outer pulsing ring
            Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.primary.withValues(
                    alpha: 0.1 + (0.3 * (1 - _animationController.value)),
                  ),
                  width: 2 + (10 * _animationController.value),
                ),
              ),
            ),
            // Inner glow
            ClipRRect(
              borderRadius: BorderRadius.circular(90),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primary.withValues(alpha: 0.1),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: AppTheme.primary,
                        size: 64,
                      ),
                      // Scanning line effect
                      Positioned(
                        top: 140 * _animationController.value,
                        child: Container(
                          width: 160,
                          height: 2,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                AppTheme.primary.withValues(alpha: 0.8),
                                Colors.transparent,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.6),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatusTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.secondaryContainer,
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.memory,
            size: 18,
            color: AppTheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Text(
            'Neural Engine Active',
            style: GoogleFonts.manrope(
              color: AppTheme.onSecondaryContainer,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisProgressBar() {
    return Container(
      width: 220,
      height: 6,
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(99),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: const LinearProgressIndicator(
          backgroundColor: Colors.transparent,
          color: AppTheme.primary,
        ),
      ),
    );
  }

  Widget _buildAnalysisBentoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(32),
        border: const Border(
          left: BorderSide(color: AppTheme.primary, width: 4),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                ),
              ],
            ),
            child: const Icon(
              Icons.filter_center_focus,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Precision Scanning',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Detecting texture, transparency, and branding.',
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.8),
              Colors.black,
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSideControl(
              Icons.photo_library_rounded,
              tooltip: 'Upload from gallery',
              onTap: _pickFromGallery,
            ),
            _buildScannerShutter(),
            _buildSideControl(
              Icons.flip_camera_android_rounded,
              tooltip: 'Switch camera',
              onTap: _toggleCamera,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideControl(
    IconData icon, {
    required String tooltip,
    VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildScannerShutter() {
    return Tooltip(
      message: 'Capture photo',
      child: GestureDetector(
        onTap: () async {
          if (_isAnalyzing || _isCapturing) return;

          if (_cameraController == null ||
              !_cameraController!.value.isInitialized) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Camera is not available. Please pick an image from your photo library instead.',
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                backgroundColor: AppTheme.error,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
              ),
            );
            return;
          }

          if (mounted) {
            setState(() => _isCapturing = true);
          } else {
            _isCapturing = true;
          }
          try {
            final XFile photo = await _cameraController!.takePicture();
            await _startAnalysis(photo, isCameraCapture: true);
          } catch (e) {
            debugPrint('Capture error: $e');
            if (mounted) {
              setState(() {
                _isAnalyzing = false;
              });
            }
          } finally {
            if (mounted) {
              setState(() => _isCapturing = false);
            } else {
              _isCapturing = false;
            }
          }
        },
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: (_isAnalyzing || _isCapturing)
                    ? Colors.grey
                    : Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
