import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/utils/workout_session_utils.dart';

void main() {
  test('summarizes squat reps instead of showing push-up counts', () {
    final session = {'exerciseType': 'squat', 'pushUps': 0, 'reps': 12};

    expect(workoutSessionReps(session), 12);
    expect(workoutSessionActivityAmount(session), 12);
    expect(workoutSessionLabel(session), '12 Squats');
  });

  test('uses legacy push-up columns when reps are missing or zero', () {
    expect(workoutSessionReps({'pushUps': 8, 'pullUps': 2}), 10);
    expect(workoutSessionReps({'reps': 0, 'pushUps': 8, 'pullUps': 2}), 10);
  });

  test('summarizes plank sessions by hold duration', () {
    final session = {'exerciseType': 'plank', 'reps': 0, 'holdSeconds': 45};

    expect(workoutSessionReps(session), 0);
    expect(workoutSessionActivityAmount(session), 45);
    expect(workoutSessionLabel(session), '45 sec Plank');
  });
}
