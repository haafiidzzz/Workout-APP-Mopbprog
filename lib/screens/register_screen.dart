// lib/screens/register_screen.dart (Black & White Premium Edition)

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math' as math;

import '../utils/motion.dart';
import '../utils/skeleton.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with TickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  late final AnimationController _floatingController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Background shapes drift slowly; stay still when reduced motion is on.
    if (AppMotion.reduced(context)) {
      _floatingController.stop();
    } else if (!_floatingController.isAnimating) {
      _floatingController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _floatingController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _registerUser() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response.session == null
                  ? 'Check your email to confirm your account, then sign in.'
                  : 'Registration successful!',
            ),
            backgroundColor: Colors.green[600],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );

        Navigator.of(context).pop();
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red[400],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Animated geometric shapes in background
          AnimatedBuilder(
            animation: _floatingController,
            builder: (context, child) {
              return Positioned(
                top: 80 - (_floatingController.value * 30),
                left: 30,
                child: Opacity(
                  opacity: 0.05,
                  child: Transform.rotate(
                    angle: _floatingController.value * math.pi * 2,
                    child: child,
                  ),
                ),
              );
            },
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                shape: BoxShape.circle,
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _floatingController,
            builder: (context, child) {
              return Positioned(
                bottom: 150 + (_floatingController.value * 40),
                right: 40,
                child: Opacity(opacity: 0.03, child: child),
              );
            },
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(40),
              ),
            ),
          ),

          // Main Content
          SafeArea(child: _buildContent()),

          // Back Button
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: FadeSlideIn(
                offsetX: -12,
                offsetY: 0,
                child: PressableScale(
                  scale: 0.9,
                  child: IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[900],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey[800]!, width: 1),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final reduced = AppMotion.reduced(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.1),

          // Header, form and actions enter one after another.
          ...AppMotion.staggered([
            // Hero Icon
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.6, end: 1),
                duration: reduced ? Duration.zero : AppMotion.slow,
                curve: AppMotion.bounce,
                builder: (context, value, child) {
                  return Transform.scale(scale: value, child: child);
                },
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.2),
                        color: Colors.white.withValues(alpha: 0.2),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.person_add_outlined,
                    size: 45,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

            // Title
            Padding(
              padding: const EdgeInsets.only(bottom: 60),
              child: Column(
                children: [
                  const Text(
                    'Create Account',
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start your fitness journey today',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[500],
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),

            // Email Field
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: _buildModernTextField(
                controller: _emailController,
                hintText: 'Email Address',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
            ),

            // Password Field
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildModernTextField(
                controller: _passwordController,
                hintText: 'Password (min. 6 characters)',
                icon: Icons.lock_outline,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: AnimatedSwitcher(
                    duration: reduced ? Duration.zero : AppMotion.fast,
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: AppMotion.exit,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.6,
                          end: 1,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      key: ValueKey<bool>(_obscurePassword),
                      color: Colors.grey[600],
                      size: 22,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
            ),

            // Password hint
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Use a strong password with letters, numbers & symbols',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ),
            ),

            // Register Button
            Padding(
              padding: const EdgeInsets.only(bottom: 32),
              child: PressableScale(
                enabled: !_isLoading,
                child: AnimatedContainer(
                  duration: reduced ? Duration.zero : AppMotion.medium,
                  curve: AppMotion.standard,
                  width: double.infinity,
                  height: 60,
                  decoration: BoxDecoration(
                    color: _isLoading ? Colors.grey[800] : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(
                          alpha: _isLoading ? 0 : 0.3,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _isLoading ? null : _registerUser,
                      borderRadius: BorderRadius.circular(16),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: reduced ? Duration.zero : AppMotion.medium,
                          switchInCurve: AppMotion.enter,
                          switchOutCurve: AppMotion.exit,
                          transitionBuilder: AppMotion.fadeThrough,
                          child: _isLoading
                              ? const SkeletonLoading(
                                  key: ValueKey('register-loading'),
                                  label: 'Creating account',
                                  child: SkeletonBlock(
                                    height: 20,
                                    width: 148,
                                    color: Colors.white24,
                                  ),
                                )
                              : Row(
                                  key: const ValueKey('register-label'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Create Account',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    TweenAnimationBuilder<double>(
                                      tween: Tween<double>(begin: 0, end: 1),
                                      duration: reduced
                                          ? Duration.zero
                                          : AppMotion.slow,
                                      curve: AppMotion.enter,
                                      builder: (context, value, child) {
                                        return Transform.translate(
                                          offset: Offset(value * 4, 0),
                                          child: child,
                                        );
                                      },
                                      child: const Icon(
                                        Icons.arrow_forward_rounded,
                                        color: Colors.black,
                                        size: 22,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Terms
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'By creating an account, you agree to our Terms of Service and Privacy Policy',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[700],
                  height: 1.5,
                ),
              ),
            ),
          ], initialDelay: const Duration(milliseconds: 60)),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildModernTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return _FocusFieldShell(
      child: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        obscureText: obscureText,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: Colors.grey[600], fontSize: 15),
          prefixIcon: Icon(icon, color: Colors.grey[600], size: 22),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 20,
          ),
        ),
      ),
    );
  }
}

/// Field container whose border brightens smoothly while the field is focused.
class _FocusFieldShell extends StatefulWidget {
  const _FocusFieldShell({required this.child});

  final Widget child;

  @override
  State<_FocusFieldShell> createState() => _FocusFieldShellState();
}

class _FocusFieldShellState extends State<_FocusFieldShell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      child: AnimatedContainer(
        duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.fast,
        curve: AppMotion.standard,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _focused ? Colors.grey[500]! : Colors.grey[800]!,
            width: 1.5,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
