import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/progress_activity.dart';
import 'package:pushup/utils/workout_session_summary.dart';

void main() {
  testWidgets('chart shows reps by local date and excludes plank holds', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final previousWeek = DateTime(monday.year, monday.month, monday.day - 1);
    final rows = [
      {'timestamp': today, 'duration': '2m', 'pushUps': 12},
      {'timestamp': today, 'exerciseType': 'squat', 'reps': 5},
      {
        'timestamp': today,
        'durationSeconds': 60,
        'exerciseType': 'plank',
        'holdSeconds': 42,
      },
      {'timestamp': previousWeek, 'durationSeconds': 300, 'reps': 8},
      {
        'timestamp': DateTime(now.year, now.month, now.day + 1),
        'durationSeconds': 600,
        'reps': 100,
      },
      {'timestamp': null, 'durationSeconds': 900, 'reps': 100},
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProgressActivity(
              sessions: rows.map(WorkoutSessionSummary.fromMap).toList(),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Total reps this week'), findsOneWidget);
    expect(find.text('17 reps'), findsOneWidget);
    expect(find.text('42s'), findsOneWidget);
    final weekday = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ][today.weekday - 1];
    await tester.ensureVisible(find.text(weekday));
    await tester.tap(find.text(weekday));
    await tester.pumpAndSettle();
    expect(find.text('Reps · $weekday'), findsOneWidget);
    expect(find.text('17 reps'), findsOneWidget);
    for (final (tab, hasOlderSession) in [
      (
        'Month',
        previousWeek.month == today.month && previousWeek.year == today.year,
      ),
      ('Year', previousWeek.year == today.year),
    ]) {
      await tester.ensureVisible(find.text(tab));
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text('Total reps this ${tab.toLowerCase()}'), findsOneWidget);
      expect(
        find.text(hasOlderSession ? '25 reps' : '17 reps'),
        findsOneWidget,
      );
    }
  });

  testWidgets('empty activity fits a narrow phone in both themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [ThemeData.dark(), ThemeData.light()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: ProgressActivity(sessions: []),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(find.text('Dec'), findsOneWidget);
      expect(find.text('0 reps'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
