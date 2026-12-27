import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_screen.dart';
import '../theme/app_theme.dart';
import '../utils/privacy_dialog.dart';
import '../widgets/responsive_layout.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmPasswordFocus = FocusNode();

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedPrivacy = false;
  bool _isSubmitting = false;

  // Live Password Strength Rules
  bool _hasLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;

  // Inline Validation Error Messages
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  bool _showPrivacyError = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_validatePasswordRules);

    _nameFocus.addListener(_onFocusChanged);
    _emailFocus.addListener(_onFocusChanged);
    _passwordFocus.addListener(_onFocusChanged);
    _confirmPasswordFocus.addListener(_onFocusChanged);

    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () {
        FocusScope.of(context).unfocus();
        PrivacyUtils.showTermsOfService(context);
      };
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () {
        FocusScope.of(context).unfocus();
        PrivacyUtils.showFullPolicy(context);
      };
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _passwordController.removeListener(_validatePasswordRules);
    _nameFocus.removeListener(_onFocusChanged);
    _emailFocus.removeListener(_onFocusChanged);
    _passwordFocus.removeListener(_onFocusChanged);
    _confirmPasswordFocus.removeListener(_onFocusChanged);
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _validatePasswordRules() {
    final password = _passwordController.text;
    setState(() {
      _hasLength = password.length >= 8;
      _hasUppercase = password.contains(RegExp(r'[A-Z]'));
      _hasLowercase = password.contains(RegExp(r'[a-z]'));
      _hasNumber = password.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = password.contains(
        RegExp(r'[!@#\$%\^&\*\(\),\.?":\{\}\|<>]'),
      );
      if (_passwordError != null && password.isNotEmpty) {
        _passwordError = null;
      }
      if (_confirmPasswordError != null &&
          _confirmPasswordController.text.isNotEmpty &&
          _confirmPasswordController.text == password) {
        _confirmPasswordError = null;
      }
    });
  }

  int _calculateStrength() {
    int score = 0;
    if (_hasLength) score++;
    if (_hasUppercase) score++;
    if (_hasLowercase) score++;
    if (_hasNumber) score++;
    if (_hasSpecialChar) score++;
    return score;
  }

  void _handleBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  void _attemptRegistration() {
    if (_isSubmitting) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    String? nameError;
    String? emailError;
    String? passwordError;
    String? confirmPasswordError;
    bool showPrivacyError = false;
    bool hasError = false;

    if (name.isEmpty) {
      nameError = 'Name is required';
      hasError = true;
    } else if (name.length < 2 || name.contains(RegExp(r'[0-9]'))) {
      nameError = 'Min 2 letters, no numbers allowed';
      hasError = true;
    }

    final emailRegex = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (email.isEmpty) {
      emailError = 'Email is required';
      hasError = true;
    } else if (!emailRegex.hasMatch(email)) {
      emailError = 'Please enter a valid email address';
      hasError = true;
    }

    if (password.isEmpty) {
      passwordError = 'Password is required';
      hasError = true;
    } else if (_calculateStrength() < 5) {
      passwordError = 'Please fulfill all password requirements';
      hasError = true;
    }

    if (confirmPassword.isEmpty) {
      confirmPasswordError = 'Please confirm your password';
      hasError = true;
    } else if (password != confirmPassword) {
      confirmPasswordError = 'Passwords do not match';
      hasError = true;
    }

    if (!_acceptedPrivacy) {
      showPrivacyError = true;
      hasError = true;
    }

    setState(() {
      _nameError = nameError;
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmPasswordError = confirmPasswordError;
      _showPrivacyError = showPrivacyError;
    });

    if (hasError) return;

    _processRegistration(name);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _processRegistration(String name) async {
    setState(() => _isSubmitting = true);

    try {
      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      await userCredential.user?.updateDisplayName(name);

      // Save profile doc in its own try/catch so a transient Firestore hiccup
      // never strands a newly-created Firebase Auth user on Registration.
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'name': name,
              'email': _emailController.text.trim(),
              'createdAt': FieldValue.serverTimestamp(),
            })
            .timeout(const Duration(seconds: 8));
      } catch (firestoreErr) {
        debugPrint(
          'Profile Firestore write deferred (displayName already synced): $firestoreErr',
        );
      }

      try {
        final firstName = name.trim().split(' ').first;
        HomeScreen.cachedName = firstName.isNotEmpty ? firstName : 'User';
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_user_name', HomeScreen.cachedName);
        await prefs.setBool('hasConsentedToPrivacy', true);
      } catch (e) {
        debugPrint("Failed to cache user preferences on registration: $e");
      }

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Registration successful! Welcome, $name.',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppTheme.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );

      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        if (e.code == 'weak-password') {
          _passwordError = 'The password provided is too weak';
        } else if (e.code == 'email-already-in-use') {
          _emailError = 'An account already exists for this email';
        } else {
          debugPrint('Registration error [${e.code}]: ${e.message}');
          _showError('Registration failed. Please try again.');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showError('An unexpected error occurred. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppTheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _buildBackgroundDecor()),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 20.0,
              ),
              child: BinnyResponsiveBody(
                maxWidth: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildIdentityHeader(),
                    const SizedBox(height: 24),
                    _buildHeadlineText(),
                    const SizedBox(height: 24),
                    _buildRegistrationForm(),
                    const SizedBox(height: 18),
                    _buildPrivacyCheckbox(),
                    const SizedBox(height: 22),
                    _buildRegisterButton(),
                    const SizedBox(height: 18),
                    _buildLoginFooter(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundDecor() {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -120,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                color: AppTheme.secondaryContainer.withValues(alpha: 0.25),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -150,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.04),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityHeader() {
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
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: AppTheme.leafGradient,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Binny',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
                letterSpacing: -0.8,
                height: 1.05,
              ),
            ),
            Text(
              'AI Waste Segregation',
              style: GoogleFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeadlineText() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Create Account',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: AppTheme.onSurface,
            letterSpacing: -1.2,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Join the movement for a cleaner, greener planet.',
          style: GoogleFonts.manrope(
            fontSize: 14,
            color: AppTheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildRegistrationForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInputLabel('Full Name'),
        _buildTextField(
          controller: _nameController,
          focusNode: _nameFocus,
          hintText: 'Enter your full name',
          prefixIcon: Icons.person_outline_rounded,
          errorText: _nameError,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
          onSubmitted: (_) => _emailFocus.requestFocus(),
        ),
        const SizedBox(height: 16),

        _buildInputLabel('Email Address'),
        _buildTextField(
          controller: _emailController,
          focusNode: _emailFocus,
          hintText: 'you@example.com',
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: _emailError,
          onChanged: (_) {
            if (_emailError != null) setState(() => _emailError = null);
          },
          onSubmitted: (_) => _passwordFocus.requestFocus(),
        ),
        const SizedBox(height: 16),

        _buildInputLabel('Password'),
        _buildTextField(
          controller: _passwordController,
          focusNode: _passwordFocus,
          hintText: '••••••••',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          errorText: _passwordError,
          onSubmitted: (_) => _confirmPasswordFocus.requestFocus(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: _passwordError != null
                  ? AppTheme.error
                  : (_passwordFocus.hasFocus
                        ? AppTheme.primary
                        : AppTheme.onSurfaceVariant.withValues(alpha: 0.5)),
            ),
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),

        const SizedBox(height: 12),
        _buildPasswordStrengthIndicator(),
        const SizedBox(height: 12),
        _buildLiveRequirements(),
        const SizedBox(height: 20),

        _buildInputLabel('Confirm Password'),
        _buildTextField(
          controller: _confirmPasswordController,
          focusNode: _confirmPasswordFocus,
          hintText: '••••••••',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: _obscureConfirmPassword,
          textInputAction: TextInputAction.done,
          errorText: _confirmPasswordError,
          onChanged: (_) {
            if (_confirmPasswordError != null) {
              setState(() => _confirmPasswordError = null);
            }
          },
          onSubmitted: (_) => _attemptRegistration(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: _confirmPasswordError != null
                  ? AppTheme.error
                  : (_confirmPasswordFocus.hasFocus
                        ? AppTheme.primary
                        : AppTheme.onSurfaceVariant.withValues(alpha: 0.5)),
            ),
            onPressed: () => setState(
              () => _obscureConfirmPassword = !_obscureConfirmPassword,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.manrope(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppTheme.onSurface,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    FocusNode? focusNode,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    Widget? suffixIcon,
    String? errorText,
  }) {
    final isFocused = focusNode?.hasFocus ?? false;
    final hasError = errorText != null;
    final prefixColor = hasError
        ? AppTheme.error
        : (isFocused
              ? AppTheme.primary
              : AppTheme.onSurfaceVariant.withValues(alpha: 0.45));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            controller: controller,
            focusNode: focusNode,
            obscureText: obscureText,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            style: GoogleFonts.manrope(
              color: AppTheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: GoogleFonts.manrope(
                color: AppTheme.onSurfaceVariant.withValues(alpha: 0.40),
                fontSize: 14,
              ),
              prefixIcon: Icon(prefixIcon, color: prefixColor, size: 20),
              suffixIcon: suffixIcon,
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
        if (hasError) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.error,
                size: 14,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  errorText,
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPasswordStrengthIndicator() {
    final int score = _calculateStrength();
    Color strengthColor = AppTheme.error;
    String strengthText = "Weak";

    if (score == 5) {
      strengthColor = AppTheme.primary;
      strengthText = "Strong";
    } else if (score >= 3) {
      strengthColor = const Color(0xFFE65100);
      strengthText = "Medium";
    }

    if (_passwordController.text.isEmpty) {
      strengthColor = AppTheme.surfaceContainerHigh;
      strengthText = "";
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Password Strength',
              style: GoogleFonts.manrope(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
            if (strengthText.isNotEmpty)
              Text(
                strengthText,
                style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: strengthColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: score / 5,
            backgroundColor: AppTheme.surfaceContainerHigh,
            color: strengthColor,
            minHeight: 6,
          ),
        ),
      ],
    );
  }

  Widget _buildLiveRequirements() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRequirementItem('At least 8 characters', _hasLength),
          _buildRequirementItem('At least 1 uppercase letter', _hasUppercase),
          _buildRequirementItem('At least 1 lowercase letter', _hasLowercase),
          _buildRequirementItem('At least 1 number', _hasNumber),
          _buildRequirementItem(
            'At least 1 special character',
            _hasSpecialChar,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementItem(
    String label,
    bool isMet, {
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 6),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 15,
            color: isMet
                ? AppTheme.primary
                : AppTheme.onSurfaceVariant.withValues(alpha: 0.45),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                fontSize: 12,
                color: isMet
                    ? AppTheme.onSurface
                    : AppTheme.onSurfaceVariant.withValues(alpha: 0.78),
                fontWeight: isMet ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _togglePrivacyAcceptance() {
    FocusScope.of(context).unfocus();
    setState(() {
      _acceptedPrivacy = !_acceptedPrivacy;
      if (_acceptedPrivacy) {
        _showPrivacyError = false;
      }
    });
  }

  Widget _buildPrivacyCheckbox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: 'Agree to Terms of Service and Privacy Policy',
              checked: _acceptedPrivacy,
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _togglePrivacyAcceptance,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: _acceptedPrivacy
                              ? AppTheme.primary
                              : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _showPrivacyError
                                ? AppTheme.error
                                : (_acceptedPrivacy
                                      ? AppTheme.primary
                                      : AppTheme.outlineVariant),
                            width: 1.8,
                          ),
                        ),
                        child: _acceptedPrivacy
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text.rich(
                  TextSpan(
                    style: GoogleFonts.manrope(
                      fontSize: 13,
                      height: 1.45,
                      color: AppTheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      const TextSpan(text: 'I agree to the '),
                      TextSpan(
                        text: 'Terms of Service',
                        recognizer: _termsRecognizer,
                        style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: AppTheme.primary,
                        ),
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Privacy Policy',
                        recognizer: _privacyRecognizer,
                        style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: AppTheme.primary,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_showPrivacyError) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.error,
                size: 14,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Please accept the Terms of Service and Privacy Policy',
                  style: GoogleFonts.manrope(
                    color: AppTheme.error,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildRegisterButton() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 58,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: _isSubmitting
            ? LinearGradient(
                colors: [
                  AppTheme.primary.withValues(alpha: 0.6),
                  AppTheme.primaryContainer.withValues(alpha: 0.6),
                ],
              )
            : AppTheme.leafGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: _isSubmitting
            ? []
            : [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.35),
                  offset: const Offset(0, 10),
                  blurRadius: 24,
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isSubmitting ? null : _attemptRegistration,
          borderRadius: BorderRadius.circular(18),
          child: _isSubmitting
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
                      'Create Account',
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
            'Already have an account?',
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
