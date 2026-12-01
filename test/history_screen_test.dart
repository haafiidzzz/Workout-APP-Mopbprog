import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/history_screen.dart';
import 'package:pushup/utils/skeleton.dart';
import 'package:pushup/utils/theme_provider.dart';

void main() {
  final now = DateTime.now().toUtc();
  String ago(int hours) =>
      now.subtract(Duration(hours: hours)).toIso8601String();

  final rows = <Map<String, dynamic>>[
    {
      'exerciseType': 'plank',
      'pushUps': 0,
      'pullUps': 0,
      'reps': 0,
      'holdSeconds': 48,
      'duration': '1m 10s',
      'durationSeconds': 70,
      'timestamp': ago(1),
    },
    {
      'exerciseType': 'squat',
      'pushUps': 0,
      'pullUps': 0,
      'reps': 15,
      'holdSeconds': 0,
      'duration': '1m 35s',
      'durationSeconds': 95,
      'timestamp': ago(2),
    },
    {
      'exerciseType': 'pushUp',
      'pushUps': 0,
      'pullUps': 6,
      'reps': 0,
      'holdSeconds': 0,
      'duration': '0m 50s',
      'durationSeconds': 0,
      'timestamp': ago(3),
    },
  ];

  Future<void> pumpHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeProvider().darkTheme,
        home: HistoryScreen(sessions: Stream.value(rows)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows skeletons until the first sessions arrive', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sessions = StreamController<List<Map<String, dynamic>>>();
    addTearDown(sessions.close);

    await tester.pumpWidget(
      MaterialApp(home: HistoryScreen(sessions: sessions.stream)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SkeletonStats), findsOneWidget);
    expect(find.byType(SkeletonChart), findsOneWidget);
    expect(find.text('Workout History'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Total Reps'), findsNothing);

    sessions.add(rows);
    await tester.pumpAndSettle();

    expect(find.byType(SkeletonStats), findsNothing);
    expect(find.byType(SkeletonChart), findsNothing);
    expect(find.text('Total Reps'), findsOneWidget);
  });

  testWidgets('lists every exercise with its own label and unit', (
    tester,
  ) async {
    await pumpHistory(tester);

    expect(find.text('Workout History'), findsOneWidget);
    expect(find.text('48s hold'), findsOneWidget);
    expect(find.text('15 reps'), findsOneWidget);
    // Legacy pull-up row stored only in pull_ups.
    expect(find.text('6 reps'), findsOneWidget);
    expect(find.text('3 sessions'), findsOneWidget);

    // Rep total excludes plank seconds: 15 squats + 6 pull-ups.
    final repsCard = find
        .ancestor(of: find.text('Total Reps'), matching: find.byType(Column))
        .first;
    expect(
      find.descendant(of: repsCard, matching: find.text('21')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Plank hold time is tracked separately and not added '
        'to reps.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('plank filter shows hold totals instead of reps', (tester) async {
    await pumpHistory(tester);

    final plankChip = find.descendant(
      of: find.byType(ListView),
      matching: find.text('Plank'),
    );
    await tester.scrollUntilVisible(
      plankChip,
      80,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(plankChip);
    await tester.pumpAndSettle();
    await tester.tap(plankChip);
    await tester.pumpAndSettle();

    expect(find.text('Total Hold'), findsOneWidget);
    expect(find.text('Best Hold'), findsOneWidget);
    expect(find.text('Plank hold per day'), findsOneWidget);
    expect(find.text('1 session'), findsOneWidget);
    expect(find.text('15 reps'), findsNothing);
  });
}
