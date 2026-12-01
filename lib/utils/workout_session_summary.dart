import 'package:flutter/material.dart';

import '../services/app_database.dart';
import 'app_colors.dart';

/// Exercise modes stored in `workout_sessions.exercise_type`.
enum WorkoutKind {
  pushUp('pushUp', 'Push-up', Icons.fitness_center_rounded, AppColors.green),
  pullUp('pullUp', 'Pull-up', Icons.sports_gymnastics_rounded, AppColors.blue),
  sitUp('sitUp', 'Sit-up', Icons.airline_seat_flat_rounded, AppColors.orange),
  squat('squat', 'Squat', Icons.accessibility_new_rounded, AppColors.purple),
  plank('plank', 'Plank', Icons.timer_rounded, AppColors.lightGreen),
  jumpingJack(
    'jumpingJack',
    'Jumping Jack',
    Icons.directions_run_rounded,
    AppColors.red,
  ),
  gluteBridge(
    'gluteBridge',
    'Glute Bridge',
    Icons.airline_seat_flat_angled_rounded,
    AppColors.purple,
  ),
  bicepsCurl(
    'bicepsCurl',
    'Biceps Curl',
    Icons.fitness_center_rounded,
    AppColors.blue,
  ),
  kneePushUp(
    'kneePushUp',
    'Knee Push-up',
    Icons.fitness_center_rounded,
    AppColors.green,
  ),
  splitSquat(
    'splitSquat',
    'Split Squat',
    Icons.accessibility_new_rounded,
    AppColors.purple,
  ),
  standingKneeRaise(
    'standingKneeRaise',
    'Standing Knee Raise',
    Icons.directions_walk_rounded,
    AppColors.red,
  );

  const WorkoutKind(this.dbValue, this.label, this.icon, this.color);

  final String dbValue;
  final String label;
  final IconData icon;
  final Color color;

  bool get isHold => this == WorkoutKind.plank;

  static WorkoutKind? fromDb(Object? value) {
    for (final kind in values) {
      if (kind.dbValue == value) return kind;
    }
    return null;
  }
}

/// One saved session, normalized across the current columns and legacy rows
/// whose counts only live in `push_ups` / `pull_ups`.
@immutable
class WorkoutSessionSummary {
  const WorkoutSessionSummary({
    required this.kind,
    required this.pushUps,
    required this.pullUps,
    required this.reps,
    required this.holdSeconds,
    required this.durationSeconds,
    required this.timestamp,
  });

  /// Builds a summary from a map produced by `AppDatabase._sessionFromRow`.
  factory WorkoutSessionSummary.fromMap(Map<String, dynamic> data) {
    final pushUps = _int(data['pushUps']);
    final pullUps = _int(data['pullUps']);
    final storedReps = _int(data['reps']);
    var kind = WorkoutKind.fromDb(data['exerciseType']);

    // Legacy rows default to `pushUp` and may only have `pull_ups` filled.
    final legacyRow = storedReps == 0 && kind != WorkoutKind.plank;
    if (legacyRow && (kind == null || kind == WorkoutKind.pushUp)) {
      if (pullUps > 0 && pushUps == 0) kind = WorkoutKind.pullUp;
    }

    final reps = kind == WorkoutKind.plank
        ? 0
        : (storedReps > 0 ? storedReps : pushUps + pullUps);

    var durationSeconds = _int(data['durationSeconds']);
    if (durationSeconds == 0) {
      durationSeconds = parseDurationText(data['duration']);
    }

    return WorkoutSessionSummary(
      kind: kind ?? WorkoutKind.pushUp,
      pushUps: pushUps,
      pullUps: pullUps,
      reps: reps,
      holdSeconds: kind == WorkoutKind.plank ? _int(data['holdSeconds']) : 0,
      durationSeconds: durationSeconds,
      timestamp: parseDatabaseDate(data['timestamp'])?.toLocal(),
    );
  }

  final WorkoutKind kind;
  final int pushUps;
  final int pullUps;

  /// Valid repetitions. Always 0 for plank.
  final int reps;

  /// Seconds held in a valid plank. Always 0 for repetition workouts.
  final int holdSeconds;

  /// Wall-clock length of the session, separate from [holdSeconds].
  final int durationSeconds;
  final DateTime? timestamp;

  bool get isHold => kind.isHold;

  /// Legacy sessions recorded push-ups and pull-ups together.
  bool get isMixedLegacy =>
      !isHold && pushUps > 0 && pullUps > 0 && reps == pushUps + pullUps;

  String get label => isMixedLegacy ? 'Push-up & Pull-up' : kind.label;

  IconData get icon => kind.icon;

  Color get color => kind.color;

  /// Main result with its unit, e.g. `12 reps` or `45s hold`.
  String get resultText {
    if (isHold) return '${formatSeconds(holdSeconds)} hold';
    if (isMixedLegacy) return '$pushUps push-ups · $pullUps pull-ups';
    return '$reps ${reps == 1 ? 'rep' : 'reps'}';
  }

  String get durationText => formatSeconds(durationSeconds);

  /// The primary value used for charts: reps, or hold seconds for plank.
  int get primaryValue => isHold ? holdSeconds : reps;

  bool isOnDay(DateTime day) {
    final t = timestamp;
    return t != null &&
        t.year == day.year &&
        t.month == day.month &&
        t.day == day.day;
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;
}

/// Parses legacy duration text such as `2m 15s` or `1h 3m`.
int parseDurationText(Object? value) {
  if (value is! String) return 0;
  var total = 0;
  for (final match in RegExp(r'(\d+)\s*([hms])').allMatches(value)) {
    final amount = int.parse(match.group(1)!);
    total += switch (match.group(2)) {
      'h' => amount * 3600,
      'm' => amount * 60,
      _ => amount,
    };
  }
  return total;
}

/// Formats seconds as `45s`, `2m 05s`, or `1h 03m`.
String formatSeconds(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;
  if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  return '${minutes}m ${secs.toString().padLeft(2, '0')}s';
}

/// Totals over a set of sessions. Repetitions never include plank seconds.
@immutable
class WorkoutTotals {
  const WorkoutTotals({
    required this.sessionCount,
    required this.repSessionCount,
    required this.holdSessionCount,
    required this.reps,
    required this.holdSeconds,
    required this.bestHoldSeconds,
    required this.durationSeconds,
  });

  factory WorkoutTotals.of(Iterable<WorkoutSessionSummary> sessions) {
    var sessionCount = 0;
    var repSessions = 0;
    var holdSessions = 0;
    var reps = 0;
    var hold = 0;
    var bestHold = 0;
    var duration = 0;
    for (final s in sessions) {
      sessionCount++;
      duration += s.durationSeconds;
      if (s.isHold) {
        holdSessions++;
        hold += s.holdSeconds;
        if (s.holdSeconds > bestHold) bestHold = s.holdSeconds;
      } else {
        repSessions++;
        reps += s.reps;
      }
    }
    return WorkoutTotals(
      sessionCount: sessionCount,
      repSessionCount: repSessions,
      holdSessionCount: holdSessions,
      reps: reps,
      holdSeconds: hold,
      bestHoldSeconds: bestHold,
      durationSeconds: duration,
    );
  }

  final int sessionCount;
  final int repSessionCount;
  final int holdSessionCount;
  final int reps;
  final int holdSeconds;
  final int bestHoldSeconds;
  final int durationSeconds;

  int get averageReps =>
      repSessionCount == 0 ? 0 : (reps / repSessionCount).round();
}
