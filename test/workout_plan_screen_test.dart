import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/workout_plan_screen.dart';
import 'package:pushup/utils/workout_plan.dart';

void main() {
  test('saved plans round-trip and validate weekly frequency', () {
    const original = WorkoutPlan(
      goal: TrainingGoal.strength,
      level: TrainingLevel.intermediate,
      days: 5,
      time: TrainingTime.evening,
    );

    final restored = WorkoutPlan.fromMetadata(original.toMetadata());
    expect(restored?.toMetadata(), original.toMetadata());
    expect(restored?.trainingDays, [0, 1, 2, 3, 5]);
    expect(
      WorkoutPlan.fromMetadata({...original.toMetadata(), 'days': 8}),
      isNull,
    );
    expect(WorkoutPlan.fromMetadata(null), isNull);
  });

  testWidgets('builds and saves a weekly plan from onboarding', (tester) async {
    WorkoutPlan? saved;
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutPlanScreen(
          onSave: (plan) async {
            attempts++;
            if (attempts == 1) throw StateError('offline');
            saved = plan;
          },
        ),
      ),
    );

    await tester.tap(find.text('Build strength'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Intermediate'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.tap(find.text('Evening'));
    await tester.tap(find.text('Build my plan'));
    await tester.pumpAndSettle();

    expect(find.text('Your weekly plan'), findsOneWidget);
    expect(find.text('Upper Body Power'), findsNWidgets(2));
    expect(find.text('Active rest'), findsNWidgets(2));
    expect(find.text('17:30'), findsOneWidget);
    expect(saved, isNull);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save your plan'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(saved?.goal, TrainingGoal.strength);
    expect(saved?.level, TrainingLevel.intermediate);
    expect(saved?.days, 5);
    expect(saved?.time, TrainingTime.evening);
  });

  testWidgets('profile shows the saved plan and reuses the editor', (
    tester,
  ) async {
    WorkoutPlan? updated;
    const initial = WorkoutPlan(goal: TrainingGoal.manageWeight, days: 2);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => WorkoutPlanScreen(
                    initial: initial,
                    inProfile: true,
                    onSave: (plan) async => updated = plan,
                  ),
                ),
              ),
              child: const Text('Workout Plan'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Workout Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Manage weight · Beginner'), findsOneWidget);

    await tester.tap(find.text('Edit plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stay active'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build my plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(updated?.goal, TrainingGoal.active);
    expect(updated?.days, initial.days);
    expect(find.text('Workout Plan'), findsOneWidget);
  });
}
