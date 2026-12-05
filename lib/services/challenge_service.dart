import 'app_database.dart';

class ChallengeDefinition {
  const ChallengeDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.exerciseType,
    required this.target,
    required this.unit,
    required this.days,
  });

  final String id;
  final String title;
  final String description;
  final String exerciseType;
  final int target;
  final String unit;
  final int days;
}

class ChallengeService {
  static const challenges = <ChallengeDefinition>[
    ChallengeDefinition(
      id: 'push-100',
      title: '100 Push-Up Week',
      description: 'Selesaikan 100 push-up dalam 7 hari.',
      exerciseType: 'pushUp',
      target: 100,
      unit: 'push-up',
      days: 7,
    ),
    ChallengeDefinition(
      id: 'plank-300',
      title: '5 Minute Plank',
      description: 'Akumulasi 300 detik plank dalam 7 hari.',
      exerciseType: 'plank',
      target: 300,
      unit: 'detik',
      days: 7,
    ),
    ChallengeDefinition(
      id: 'squat-150',
      title: '150 Squat Week',
      description: 'Selesaikan 150 squat dalam 7 hari.',
      exerciseType: 'squat',
      target: 150,
      unit: 'squat',
      days: 7,
    ),
  ];

  static int calculateProgress(
    ChallengeDefinition challenge,
    List<Map<String, dynamic>> sessions, {
    DateTime? joinedAt,
  }) {
    final now = DateTime.now();
    final start =
        joinedAt ??
        DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: challenge.days - 1));
    final end = joinedAt?.add(Duration(days: challenge.days));

    return sessions.fold<int>(0, (total, session) {
      if (session['exerciseType'] != challenge.exerciseType) return total;
      final timestamp = parseDatabaseDate(session['timestamp']);
      if (timestamp == null ||
          timestamp.isBefore(start) ||
          timestamp.isAfter(now) ||
          (end != null && !timestamp.isBefore(end))) {
        return total;
      }

      if (challenge.exerciseType == 'plank') {
        return total + ((session['holdSeconds'] as num?)?.toInt() ?? 0);
      }
      if (challenge.exerciseType == 'pushUp') {
        return total + ((session['pushUps'] as num?)?.toInt() ?? 0);
      }
      if (challenge.exerciseType == 'pullUp') {
        return total + ((session['pullUps'] as num?)?.toInt() ?? 0);
      }
      return total + ((session['reps'] as num?)?.toInt() ?? 0);
    });
  }
}
