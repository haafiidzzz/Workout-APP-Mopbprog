int workoutSessionReps(Map<String, dynamic> session) {
  final reps = session['reps'];
  if (reps is num && reps > 0) return reps.toInt();

  final pushUps = session['pushUps'];
  final pullUps = session['pullUps'];
  return (pushUps is num ? pushUps.toInt() : 0) +
      (pullUps is num ? pullUps.toInt() : 0);
}

int workoutSessionActivityAmount(Map<String, dynamic> session) {
  if (session['exerciseType'] == 'plank') {
    final holdSeconds = session['holdSeconds'];
    return holdSeconds is num ? holdSeconds.toInt() : 0;
  }
  return workoutSessionReps(session);
}

String workoutSessionLabel(Map<String, dynamic> session) {
  final exerciseType = session['exerciseType'] as String? ?? 'pushUp';
  if (exerciseType == 'plank') {
    final holdSeconds = workoutSessionActivityAmount(session);
    return '$holdSeconds sec Plank';
  }

  final count = workoutSessionReps(session);
  final exerciseLabel = switch (exerciseType) {
    'pushUp' => count == 1 ? 'Push-up' : 'Push-ups',
    'pullUp' => count == 1 ? 'Pull-up' : 'Pull-ups',
    'sitUp' => count == 1 ? 'Sit-up' : 'Sit-ups',
    'squat' => count == 1 ? 'Squat' : 'Squats',
    _ => count == 1 ? 'Rep' : 'Reps',
  };
  return '$count $exerciseLabel';
}
