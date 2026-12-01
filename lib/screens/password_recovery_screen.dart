import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_colors.dart';
import '../utils/motion.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({super.key});

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    try {
      final auth = Supabase.instance.client.auth;
      await auth.updateUser(UserAttributes(password: _passwordController.text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated. Sign in again.')),
        );
      }
      await auth.signOut();
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    // Smooths the layout shift when a validation message appears or clears.
    Widget growWithErrors(Widget field) => AnimatedSize(
      duration: reduced ? Duration.zero : AppMotion.fast,
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: field,
    );

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text('Reset password'),
        backgroundColor: AppColors.background(context),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: AppMotion.staggered([
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(
                  'Choose a new password for your account.',
                  style: TextStyle(color: AppColors.secondaryText(context)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: growWithErrors(
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password',
                    ),
                    validator: (value) => (value?.length ?? 0) < 6
                        ? 'Use at least 6 characters'
                        : null,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: growWithErrors(
                  TextFormField(
                    controller: _confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm new password',
                    ),
                    validator: (value) => value != _passwordController.text
                        ? 'Passwords do not match'
                        : null,
                  ),
                ),
              ),
              PressableScale(
                enabled: !_isSaving,
                child: FilledButton(
                  onPressed: _isSaving ? null : _savePassword,
                  child: AnimatedSwitcher(
                    duration: reduced ? Duration.zero : AppMotion.medium,
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: AppMotion.exit,
                    transitionBuilder: AppMotion.fadeThrough,
                    child: Text(
                      _isSaving ? 'Saving...' : 'Update password',
                      key: ValueKey<bool>(_isSaving),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
