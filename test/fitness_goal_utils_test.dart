import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/utils/fitness_goal_utils.dart';

void main() {
  test('provides distinct fitness goal labels and recommendations', () {
    expect(fitnessGoalLabel('cut'), 'Cut');
    expect(fitnessGoalLabel('bulk'), 'Bulk');
    expect(fitnessGoalLabel('maintain'), 'Maintain');
    expect(fitnessGoalDescription('cut'), contains('fat loss'));
    expect(fitnessGoalDescription('bulk'), contains('recovery'));
  });

  test('summarizes the goal and weekly workout target', () {
    expect(fitnessGoalDetails('bulk', 4), 'Bulk · 4 workouts/week');
  });
}
