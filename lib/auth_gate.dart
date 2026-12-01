// lib/auth_gate.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/password_recovery_screen.dart';
import 'screens/workout_plan_screen.dart';
import 'services/app_database.dart';
import 'utils/motion.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = AppDatabase.currentUser;
        final plan = user == null ? null : AppDatabase.workoutPlanFor(user);
        final Widget screen;
        if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          screen = const PasswordRecoveryScreen(
            key: ValueKey('password-recovery'),
          );
        } else if (user == null) {
          screen = const LoginScreen(key: ValueKey('login'));
        } else if (plan == null) {
          screen = WorkoutPlanScreen(
            key: ValueKey('onboarding-${user.id}'),
            onSave: (plan) => AppDatabase.saveWorkoutPlan(user.id, plan),
          );
        } else {
          screen = MainScreen(
            key: ValueKey('main-${user.id}'),
            userId: user.id,
            plan: plan,
          );
        }

        // Cross-fade between signed-out, signed-in, and recovery states so
        // logging in or out never cuts abruptly.
        return AnimatedSwitcher(
          duration: AppMotion.slow,
          reverseDuration: AppMotion.medium,
          switchInCurve: AppMotion.enter,
          switchOutCurve: AppMotion.exit,
          transitionBuilder: AppMotion.fadeThrough,
          child: screen,
        );
      },
    );
  }
}
