import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/workout_summary_screen.dart';
import 'package:pushup/services/pose/exercise_tracker.dart';
import 'package:pushup/utils/theme_provider.dart';

void main() {
  const result = WorkoutResult(
    sessionId: '11111111-1111-4111-8111-111111111111',
    exercise: Exercise.squat,
    reps: 12,
    holdSeconds: 0,
    durationSeconds: 95,
  );

  Future<void> pump(WidgetTester tester, WorkoutSaver saver) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeProvider().darkTheme,
        home: WorkoutSummaryScreen(result: result, saver: saver),
      ),
    );
  }

  testWidgets('shows the result and confirms the save', (tester) async {
    final saved = <String>[];
    await pump(tester, (r) async => saved.add(r.sessionId));
    await tester.pumpAndSettle();

    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Valid reps'), findsOneWidget);
    expect(find.text('1m 35s'), findsOneWidget);
    expect(find.text('Saved to your history'), findsOneWidget);
    expect(saved, [result.sessionId]);
  });

  testWidgets('keeps the summary on failure and retries with the same id', (
    tester,
  ) async {
    final attempts = <String>[];
    var fail = true;
    await pump(tester, (r) async {
      attempts.add(r.sessionId);
      if (fail) throw Exception('offline');
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('Not saved yet'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();

    expect(find.text('Saved to your history'), findsOneWidget);
    expect(attempts, [result.sessionId, result.sessionId]);
  });

  testWidgets('ignores repeated taps while a save is in flight', (
    tester,
  ) async {
    final pending = Completer<void>();
    var calls = 0;
    var first = true;
    await pump(tester, (r) {
      calls++;
      if (first) {
        first = false;
        return Future<void>.error(Exception('offline'));
      }
      return pending.future;
    });
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try Again'));
    await tester.pump();
    // Button is gone while saving; a second tap cannot start another save.
    expect(find.text('Try Again'), findsNothing);
    expect(calls, 2);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Saved to your history'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('plank shows hold time instead of reps', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutSummaryScreen(
          result: const WorkoutResult(
            sessionId: '22222222-2222-4222-8222-222222222222',
            exercise: Exercise.plank,
            reps: 0,
            holdSeconds: 48,
            durationSeconds: 70,
          ),
          saver: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hold time'), findsOneWidget);
    expect(find.text('48s'), findsOneWidget);
  });
}
