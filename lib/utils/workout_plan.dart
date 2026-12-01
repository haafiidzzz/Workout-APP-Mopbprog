enum TrainingGoal {
  manageWeight('Manage weight', 'Full-body movement and core training'),
  strength('Build strength', 'Upper-body and core strength'),
  mobility('Improve mobility', 'Controlled bodyweight movement'),
  active('Stay active', 'A balanced weekly routine');

  const TrainingGoal(this.label, this.description);
  final String label;
  final String description;
}

enum TrainingLevel {
  beginner('Beginner', 'New to working out or getting back into it'),
  intermediate('Intermediate', 'Exercise a few times a week'),
  advanced('Advanced', 'Train regularly and want a challenge');

  const TrainingLevel(this.label, this.description);
  final String label;
  final String description;
}

enum TrainingTime {
  morning('Morning', '06:00'),
  midday('Midday', '12:00'),
  evening('Evening', '17:30'),
  night('Night', '20:00');

  const TrainingTime(this.label, this.clock);
  final String label;
  final String clock;
}

class WorkoutPlan {
  const WorkoutPlan({
    this.goal = TrainingGoal.active,
    this.level = TrainingLevel.beginner,
    this.days = 3,
    this.time = TrainingTime.morning,
  }) : assert(days >= 2 && days <= 6);

  final TrainingGoal goal;
  final TrainingLevel level;
  final int days;
  final TrainingTime time;

  static WorkoutPlan? fromMetadata(Object? value) {
    if (value is! Map) return null;
    final goal = _byName(TrainingGoal.values, value['goal']);
    final level = _byName(TrainingLevel.values, value['level']);
    final time = _byName(TrainingTime.values, value['time']);
    final days = value['days'];
    if (goal == null ||
        level == null ||
        time == null ||
        days is! int ||
        days < 2 ||
        days > 6) {
      return null;
    }
    return WorkoutPlan(goal: goal, level: level, time: time, days: days);
  }

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }

  Map<String, Object> toMetadata() => {
    'goal': goal.name,
    'level': level.name,
    'days': days,
    'time': time.name,
  };

  WorkoutPlan copyWith({
    TrainingGoal? goal,
    TrainingLevel? level,
    int? days,
    TrainingTime? time,
  }) => WorkoutPlan(
    goal: goal ?? this.goal,
    level: level ?? this.level,
    days: days ?? this.days,
    time: time ?? this.time,
  );

  /// Training days in Monday-to-Sunday order, indexed from zero.
  List<int> get trainingDays => const {
    2: [1, 4],
    3: [0, 2, 4],
    4: [0, 1, 3, 5],
    5: [0, 1, 2, 3, 5],
    6: [0, 1, 2, 3, 4, 5],
  }[days]!;
}
