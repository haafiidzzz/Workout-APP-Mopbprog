import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/utils/workout_session_summary.dart';

void main() {
  group('WorkoutSessionSummary.fromMap', () {
    test('new movements use their own labels and repetition counts', () {
      for (final kind in [
        WorkoutKind.jumpingJack,
        WorkoutKind.gluteBridge,
        WorkoutKind.bicepsCurl,
        WorkoutKind.kneePushUp,
        WorkoutKind.splitSquat,
        WorkoutKind.standingKneeRaise,
      ]) {
        final summary = WorkoutSessionSummary.fromMap({
          'exerciseType': kind.dbValue,
          'reps': 12,
        });
        expect(summary.kind, kind);
        expect(summary.label, kind.label);
        expect(summary.resultText, '12 reps');
      }
    });

    test('reads current rep sessions from reps', () {
      final s = WorkoutSessionSummary.fromMap({
        'exerciseType': 'squat',
        'pushUps': 0,
        'pullUps': 0,
        'reps': 15,
        'holdSeconds': 0,
        'durationSeconds': 95,
        'timestamp': '2026-11-20T10:00:00Z',
      });
      expect(s.kind, WorkoutKind.squat);
      expect(s.reps, 15);
      expect(s.resultText, '15 reps');
      expect(s.durationText, '1m 35s');
      expect(s.label, 'Squat');
    });

    test('plank reports hold seconds and never reps', () {
      final s = WorkoutSessionSummary.fromMap({
        'exerciseType': 'plank',
        'reps': 0,
        'holdSeconds': 48,
        'durationSeconds': 70,
      });
      expect(s.isHold, isTrue);
      expect(s.reps, 0);
      expect(s.holdSeconds, 48);
      expect(s.primaryValue, 48);
      expect(s.resultText, '48s hold');
      expect(s.durationSeconds, 70);
    });

    test('legacy pull-up rows with reps = 0 are read from pull_ups', () {
      final s = WorkoutSessionSummary.fromMap({
        'exerciseType': 'pushUp',
        'pushUps': 0,
        'pullUps': 7,
        'reps': 0,
        'duration': '2m 5s',
        'durationSeconds': 0,
      });
      expect(s.kind, WorkoutKind.pullUp);
      expect(s.reps, 7);
      expect(s.label, 'Pull-up');
      expect(s.durationSeconds, 125);
    });

    test('legacy rows with both counts keep both labels', () {
      final s = WorkoutSessionSummary.fromMap({
        'exerciseType': null,
        'pushUps': 10,
        'pullUps': 4,
        'reps': null,
      });
      expect(s.reps, 14);
      expect(s.isMixedLegacy, isTrue);
      expect(s.resultText, '10 push-ups · 4 pull-ups');
    });
  });

  test('totals keep reps and plank seconds apart', () {
    final totals = WorkoutTotals.of([
      WorkoutSessionSummary.fromMap({
        'exerciseType': 'pushUp',
        'pushUps': 20,
        'reps': 20,
        'durationSeconds': 60,
      }),
      WorkoutSessionSummary.fromMap({
        'exerciseType': 'sitUp',
        'reps': 10,
        'durationSeconds': 40,
      }),
      WorkoutSessionSummary.fromMap({
        'exerciseType': 'plank',
        'holdSeconds': 90,
        'durationSeconds': 120,
      }),
    ]);
    expect(totals.reps, 30);
    expect(totals.holdSeconds, 90);
    expect(totals.bestHoldSeconds, 90);
    expect(totals.durationSeconds, 220);
    expect(totals.averageReps, 15);
    expect(totals.sessionCount, 3);
  });

  test('formatSeconds and parseDurationText', () {
    expect(formatSeconds(0), '0s');
    expect(formatSeconds(65), '1m 05s');
    expect(formatSeconds(3720), '1h 02m');
    expect(parseDurationText('1h 3m'), 3780);
    expect(parseDurationText(null), 0);
  });
}
