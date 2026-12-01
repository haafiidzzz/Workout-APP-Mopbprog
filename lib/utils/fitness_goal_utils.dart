String fitnessGoalLabel(Object? goal) => switch (goal) {
  'cut' => 'Cut',
  'bulk' => 'Bulk',
  _ => 'Maintain',
};

String fitnessGoalDescription(Object? goal) => switch (goal) {
  'cut' =>
    'Aim for steady fat loss, 3-4 training days, strength work, and regular daily movement.',
  'bulk' =>
    'Aim for 3-5 strength-training days, progress gradually, and leave time for recovery.',
  _ =>
    'Aim for 3 balanced training days, regular movement, and habits you can maintain.',
};

String fitnessGoalDetails(Object? goal, int weeklyWorkoutGoal) {
  return '${fitnessGoalLabel(goal)} · $weeklyWorkoutGoal workouts/week';
}
