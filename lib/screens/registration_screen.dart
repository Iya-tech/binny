import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_screen.dart';
import '../theme/app_theme.dart';
import '../utils/privacy_dialog.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  // Input Controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Focus Nodes for glowing inputs
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmPasswordFocus = FocusNode();

  // UI State
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedPrivacy = false;
  bool _isSubmitting = false;

  // Password Validation State
  bool _hasLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;

  // Validation Error Messages
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  bool _showPrivacyError = false;

  void _onInputChanged() {
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    // Listen to password changes for live validation
    _passwordController.addListener(_validatePasswordRules);
    // Listen to other fields for button state updates
    _nameController.addListener(_onInputChanged);
    _emailController.addListener(_onInputChanged);
    _confirmPasswordController.addListener(_onInputChanged);

    // Focus state listeners
    _nameFocus.addListener(() => setState(() {}));
    _emailFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));
    _confirmPasswordFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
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

    // 1. Validate Name
    if (name.isEmpty) {
      nameError = 'Name is required';
      hasError = true;
    } else if (name.length < 2 || name.contains(RegExp(r'[0-9]'))) {
      nameError = 'Invalid name format (no numbers, min 2 chars)';
      hasError = true;
    }

    // 2. Validate Email (supports any valid 2+ char TLD)
    final emailRegex = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (email.isEmpty) {
      emailError = 'Email is required';
      hasError = true;
    } else if (!emailRegex.hasMatch(email)) {
      emailError = 'Enter a valid email address';
      hasError = true;
    }

    // 3. Validate Password Strength
    if (password.isEmpty) {
      passwordError = 'Password is required';
      hasError = true;
    } else if (_calculateStrength() < 5) {
      passwordError = 'Please fulfill all password requirements';
      hasError = true;
    }

    // 4. Validate Password Match
    if (confirmPassword.isEmpty) {
      confirmPasswordError = 'Please confirm your password';
      hasError = true;
    } else if (password != confirmPassword) {
      confirmPasswordError = 'Passwords do not match';
      hasError = true;
    }

    // 5. Validate Privacy Policy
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

    // Process Registration outside setState
    _processRegistration(name);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _processRegistration(String name) async {
    setState(() => _isSubmitting = true);

    // Show loading state
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      ),
    );

    try {
      // 1. Create Auth User and sync display name
      UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      await userCredential.user?.updateDisplayName(name);

      // 2. Save additional data to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .set({
            'name': name,
            'email': _emailController.text.trim(),
            'createdAt': FieldValue.serverTimestamp(),
          });

      // Set static memory and local cache for the greeting on the Home screen
      try {
        final firstName = name.trim().split(' ').first;
        HomeScreen.cachedName = firstName;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_user_name', firstName);
      } catch (e) {
        debugPrint("Failed to cache name on registration: $e");
      }

      if (!mounted) return;

      // Hide loading
      Navigator.pop(context);
      setState(() => _isSubmitting = false);

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registration successful! Welcome, $name.'),
          backgroundColor: AppTheme.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );

      // Redirect to Home Screen
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      // Hide loading
      Navigator.pop(context);

      setState(() {
        _isSubmitting = false;
        if (e.code == 'weak-password') {
          _passwordError = 'The password provided is too weak.';
        } else if (e.code == 'email-already-in-use') {
          _emailError = 'An account already exists for this email.';
        } else {
          // Log internally — never show raw Firebase messages to users
          debugPrint('Registration error [${e.code}]: ${e.message}');
          _showError('Registration failed. Please try again.');
        }
      });
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      setState(() => _isSubmitting = false);
      _showError('An unexpected error occurred. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight,
            child: _buildBackgroundDecor(),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 20.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildIdentityHeader(),
                  const SizedBox(height: 20),
                  _buildHeadlineText(),
                  const SizedBox(height: 24),
                  _buildRegistrationForm(),
                  const SizedBox(height: 16),
                  _buildPrivacyCheckbox(),
                  const SizedBox(height: 20),
                  _buildRegisterButton(),
                  const SizedBox(height: 16),
                  _buildLoginFooter(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundDecor() {
    return Stack(
      children: [
        Positioned(
          top: -80,
          right: -80,
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              color: AppTheme.secondaryContainer.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          bottom: -100,
          left: -100,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIdentityHeader() {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: AppTheme.leafGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF40493D).withValues(alpha: 0.08),
                blurRadius: 64,
                offset: const Offset(0, 32),
              ),
            ],
          ),
          child: const Icon(Icons.eco, color: Colors.white, size: 32),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Binny',
              style: AppTheme.headline.copyWith(
                fontSize: 24,
                color: AppTheme.primary,
              ),
            ),
            Text(
              'AI Waste Segregation',
              style: AppTheme.body.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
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
        Text('Create Account', style: AppTheme.headline.copyWith(fontSize: 36)),
        const SizedBox(height: 8),
        Text(
          'Join the movement for a cleaner, greener planet.',
          style: AppTheme.body.copyWith(
            fontSize: 14,
            color: AppTheme.onSurfaceVariant,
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
          hintText: 'Enter your name',
          prefixIcon: Icons.person_outline,
          errorText: _nameError,
        ),
        const SizedBox(height: 16),

        _buildInputLabel('Email Address'),
        _buildTextField(
          controller: _emailController,
          focusNode: _emailFocus,
          hintText: 'hello@nature.com',
          prefixIcon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          errorText: _emailError,
        ),
        const SizedBox(height: 16),

        _buildInputLabel('Password'),
        _buildTextField(
          controller: _passwordController,
          focusNode: _passwordFocus,
          hintText: '••••••••',
          prefixIcon: Icons.lock_outline,
          obscureText: _obscurePassword,
          errorText: _passwordError,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: _passwordFocus.hasFocus
                  ? AppTheme.primary
                  : AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),

        const SizedBox(height: 12),
        _buildPasswordStrengthIndicator(),
        const SizedBox(height: 16),
        _buildLiveRequirements(),
        const SizedBox(height: 24),

        _buildInputLabel('Confirm Password'),
        _buildTextField(
          controller: _confirmPasswordController,
          focusNode: _confirmPasswordFocus,
          hintText: '••••••••',
          prefixIcon: Icons.lock_outline,
          obscureText: _obscureConfirmPassword,
          errorText: _confirmPasswordError,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: _confirmPasswordFocus.hasFocus
                  ? AppTheme.primary
                  : AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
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
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        label,
        style: AppTheme.body.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF1A1C1C),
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
    Widget? suffixIcon,
    String? errorText,
  }) {
    final isFocused = focusNode?.hasFocus ?? false;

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
              color: errorText != null
                  ? AppTheme.error.withValues(alpha: 0.6)
                  : (isFocused
                        ? AppTheme.primary
                        : AppTheme.outlineVariant.withValues(alpha: 0.25)),
              width: 1.5,
            ),
            boxShadow: [
              if (isFocused && errorText == null)
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                )
              else if (errorText != null)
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
            controller: controller,
            focusNode: focusNode,
            obscureText: obscureText,
            keyboardType: keyboardType,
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
              prefixIcon: Icon(
                prefixIcon,
                color: isFocused
                    ? AppTheme.primary
                    : AppTheme.onSurfaceVariant.withValues(alpha: 0.45),
                size: 20,
              ),
              suffixIcon: suffixIcon,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.error,
                size: 13,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  errorText,
                  style: GoogleFonts.manrope(
                    fontSize: 11,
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
    int score = _calculateStrength();
    Color strengthColor = AppTheme.error; // Weak
    String strengthText = "Weak";

    if (score == 5) {
      strengthColor = AppTheme.primary; // Strong
      strengthText = "Strong";
    } else if (score >= 3) {
      strengthColor = Colors.orange; // Medium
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
                  fontWeight: FontWeight.bold,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildRequirementItem('At least 8 characters', _hasLength),
        _buildRequirementItem('At least 1 uppercase letter', _hasUppercase),
        _buildRequirementItem('At least 1 lowercase letter', _hasLowercase),
        _buildRequirementItem('At least 1 number', _hasNumber),
        _buildRequirementItem('At least 1 special character', _hasSpecialChar),
      ],
    );
  }

  Widget _buildRequirementItem(String label, bool isMet) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 14,
            color: isMet
                ? AppTheme.primary
                : AppTheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: 12,
              color: isMet
                  ? AppTheme.onSurface
                  : AppTheme.onSurfaceVariant.withValues(alpha: 0.6),
              fontWeight: isMet ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCheckbox() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: _acceptedPrivacy,
            onChanged: (value) =>
                setState(() => _acceptedPrivacy = value ?? false),
            activeColor: AppTheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    color: AppTheme.onSurfaceVariant,
                  ),
                  children: [
                    const TextSpan(text: 'I agree to the '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: GestureDetector(
                        onTap: () => PrivacyUtils.showFullPolicy(context),
                        child: Text(
                          'Terms of Service',
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                            decoration: TextDecoration.underline,
                            decorationColor: AppTheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const TextSpan(text: ' and '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: GestureDetector(
                        onTap: () => PrivacyUtils.showFullPolicy(context),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF0D631B,
                            ).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(
                                0xFF0D631B,
                              ).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.open_in_new,
                                size: 11,
                                color: Color(0xFF0D631B),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Privacy Policy',
                                style: GoogleFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0D631B),
                                  decoration: TextDecoration.underline,
                                  decorationColor: const Color(0xFF0D631B),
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
              if (_showPrivacyError)
                const Padding(
                  padding: EdgeInsets.only(top: 4.0),
                  child: Text(
                    'You must accept the Privacy Policy',
                    style: TextStyle(
                      color: Color(0xFFBA1A1A),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterButton() {
    return GestureDetector(
      onTap: _attemptRegistration,
      child: Container(
        height: 58,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: AppTheme.leafGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.35),
              offset: const Offset(0, 10),
              blurRadius: 24,
            ),
          ],
        ),
        child: Row(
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
    );
  }

  Widget _buildLoginFooter() {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Already have an account?',
            style: GoogleFonts.manrope(
              color: AppTheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => Navigator.pop(context),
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
        ],
      ),
    );
  }
}
