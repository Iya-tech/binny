import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_layout.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  String? _errorMessage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _emailFocus.removeListener(_onFocusChanged);
    _emailController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  Future<void> _sendResetLink() async {
    if (_isLoading) return;
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() => _errorMessage = 'Email is required');
      return;
    }

    final emailRegex = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (!emailRegex.hasMatch(email)) {
      setState(() => _errorMessage = 'Please enter a valid email address');
      return;
    }

    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      if (!mounted) return;
      setState(() {
        _errorMessage = null;
        _isLoading = false;
      });

      Navigator.pushNamed(context, '/reset-success', arguments: email);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'invalid-email') {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Please enter a valid email address';
        });
      } else if (e.code == 'too-many-requests') {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Too many requests. Please wait a few minutes and try again';
        });
      } else if (e.code == 'network-request-failed') {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Network error. Please check your connection';
        });
      } else {
        // Avoid account enumeration by routing to generic success confirmation
        setState(() => _isLoading = false);
        Navigator.pushNamed(context, '/reset-success', arguments: email);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'An unexpected error occurred. Please try again';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: BinnyResponsiveBody(
            maxWidth: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopHeader(),
                const SizedBox(height: 36),
                _buildVisualHero(),
                const SizedBox(height: 24),
                _buildInstructionSection(),
                const SizedBox(height: 28),
                _buildEmailField(),
                const SizedBox(height: 22),
                _buildSubmitButton(),
                const SizedBox(height: 24),
                _buildLoginFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Row(
      children: [
        Material(
          color: AppTheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: _handleBack,
            borderRadius: BorderRadius.circular(12),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.arrow_back_rounded,
                color: AppTheme.primary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: AppTheme.leafGradient,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 19),
        ),
        const SizedBox(width: 10),
        Text(
          'Binny',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
            letterSpacing: -0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildVisualHero() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: AppTheme.secondaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.14),
            width: 1.5,
          ),
        ),
        child: const Icon(
          Icons.lock_reset_rounded,
          color: AppTheme.primary,
          size: 34,
        ),
      ),
    );
  }

  Widget _buildInstructionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reset Password',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: AppTheme.onSurface,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Enter your registered email address and we will send you a link to reset your password.',
          style: GoogleFonts.manrope(
            fontSize: 15,
            height: 1.55,
            color: AppTheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEmailField() {
    final isFocused = _emailFocus.hasFocus;
    final hasError = _errorMessage != null;
    final iconColor = hasError
        ? AppTheme.error
        : (isFocused
              ? AppTheme.primary
              : AppTheme.onSurfaceVariant.withValues(alpha: 0.45));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Email Address',
          style: GoogleFonts.manrope(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppTheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasError
                  ? AppTheme.error.withValues(alpha: 0.75)
                  : (isFocused
                        ? AppTheme.primary
                        : AppTheme.outlineVariant.withValues(alpha: 0.35)),
              width: 1.5,
            ),
            boxShadow: [
              if (isFocused && !hasError)
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                )
              else if (hasError)
                BoxShadow(
                  color: AppTheme.error.withValues(alpha: 0.08),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                )
              else
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
            ],
          ),
          child: TextField(
            controller: _emailController,
            focusNode: _emailFocus,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorMessage != null) setState(() => _errorMessage = null);
            },
            onSubmitted: (_) => _sendResetLink(),
            style: GoogleFonts.manrope(
              color: AppTheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: 'you@example.com',
              hintStyle: GoogleFonts.manrope(
                color: AppTheme.onSurfaceVariant.withValues(alpha: 0.40),
                fontSize: 14,
              ),
              prefixIcon: Icon(
                Icons.mail_outline_rounded,
                color: iconColor,
                size: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
        if (hasError) _buildErrorFeedback(),
      ],
    );
  }

  Widget _buildErrorFeedback() {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 2),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.error,
            size: 14,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              _errorMessage!,
              style: GoogleFonts.manrope(
                color: AppTheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 58,
      decoration: BoxDecoration(
        gradient: _isLoading
            ? LinearGradient(
                colors: [
                  AppTheme.primary.withValues(alpha: 0.6),
                  AppTheme.primaryContainer.withValues(alpha: 0.6),
                ],
              )
            : AppTheme.leafGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: _isLoading
            ? []
            : [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.30),
                  offset: const Offset(0, 10),
                  blurRadius: 24,
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _sendResetLink,
          borderRadius: BorderRadius.circular(18),
          child: _isLoading
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Send Reset Link',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildLoginFooter() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          Text(
            'Remembered your password?',
            style: GoogleFonts.manrope(
              color: AppTheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _handleBack,
              child: Text(
                'Login',
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppTheme.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: AppTheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
