import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // Logic Controllers
  final _emailController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  String? _errorMessage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  Future<void> _sendResetLink() async {
    if (_isLoading) return;
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() => _errorMessage = 'Please enter your email address.');
      return;
    }

    // Client-side format check before hitting Firebase
    final emailRegex = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (!emailRegex.hasMatch(email)) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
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

      // Proceed to global success feedback screen
      Navigator.pushNamed(context, '/reset-success', arguments: email);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'invalid-email') {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Please enter a valid email address.';
        });
      } else if (e.code == 'too-many-requests') {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Too many requests. Please wait a few minutes and try again.';
        });
      } else if (e.code == 'network-request-failed') {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Network error. Please check your internet connection.';
        });
      } else {
        // Avoid user-enumeration by still navigating to the generic success screen
        setState(() => _isLoading = false);
        Navigator.pushNamed(context, '/reset-success', arguments: email);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'An unexpected error occurred. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppTheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: AppTheme.leafGradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.eco, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              'Binny',
              style: AppTheme.headline.copyWith(
                fontSize: 24,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),

              // Stylized visual header
              _buildVisualHero(),

              const SizedBox(height: 16),

              // Instructional Typography
              _buildInstructionSection(),

              const SizedBox(height: 24),

              // Email Recovery Form
              _buildEmailField(),

              const SizedBox(height: 16),

              // Recovery Action
              _buildSubmitButton(),

              const SizedBox(height: 24),

              // Navigation back to Login
              _buildLoginFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVisualHero() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -24,
          left: -24,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: const Color(0xFFACF4A4).withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Transform.rotate(
          angle: -0.05,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: AppTheme.leafGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.15),
                  offset: const Offset(0, 8),
                  blurRadius: 32,
                ),
              ],
            ),
            child: const Icon(Icons.eco, color: Colors.white, size: 40),
          ),
        ),
      ],
    );
  }

  Widget _buildInstructionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reset Password', style: AppTheme.headline.copyWith(fontSize: 40)),
        const SizedBox(height: 16),
        Text(
          'Enter your registered email to receive a reset link',
          style: AppTheme.body.copyWith(
            fontSize: 18,
            height: 1.4,
            color: AppTheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildEmailField() {
    final isFocused = _emailFocus.hasFocus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Email Address',
          style: AppTheme.body.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1A1C1C),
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
              color: _errorMessage != null
                  ? AppTheme.error.withValues(alpha: 0.6)
                  : (isFocused
                        ? AppTheme.primary
                        : AppTheme.outlineVariant.withValues(alpha: 0.25)),
              width: 1.5,
            ),
            boxShadow: [
              if (isFocused && _errorMessage == null)
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                )
              else if (_errorMessage != null)
                BoxShadow(
                  color: AppTheme.error.withValues(alpha: 0.05),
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
              hintText: 'nature@binny.com',
              hintStyle: GoogleFonts.manrope(
                color: AppTheme.onSurfaceVariant.withValues(alpha: 0.40),
                fontSize: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 18,
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Icon(
                  Icons.mail_outline,
                  color: _errorMessage != null
                      ? AppTheme.error
                      : (isFocused
                            ? AppTheme.primary
                            : const Color(0x66000000)),
                ),
              ),
            ),
          ),
        ),
        if (_errorMessage != null) _buildErrorFeedback(),
      ],
    );
  }

  Widget _buildErrorFeedback() {
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 4),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: AppTheme.error, size: 14),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              _errorMessage!,
              style: GoogleFonts.manrope(
                color: AppTheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _sendResetLink,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        decoration: BoxDecoration(
          gradient: _isLoading
              ? LinearGradient(
                  colors: [
                    AppTheme.primary.withValues(alpha: 0.6),
                    AppTheme.primaryContainer.withValues(alpha: 0.6),
                  ],
                )
              : AppTheme.leafGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isLoading
              ? []
              : [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                    offset: const Offset(0, 8),
                    blurRadius: 24,
                  ),
                ],
        ),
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
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, color: Colors.white),
                ],
              ),
      ),
    );
  }

  Widget _buildLoginFooter() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 32.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Remembered your password?',
              style: AppTheme.body.copyWith(fontSize: 14),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Log In',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
