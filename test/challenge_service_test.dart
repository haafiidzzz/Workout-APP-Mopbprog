import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/challenge_service.dart';

void main() {
  test('calculates push-up progress only from the active challenge week', () {
    final challenge = ChallengeService.challenges.first;
    final now = DateTime.now();

    final sessions = <Map<String, dynamic>>[
      {
        'exerciseType': 'pushUp',
        'pushUps': 40,
        'reps': 40,
        'timestamp': now.subtract(const Duration(days: 1)).toIso8601String(),
      },
      {
        'exerciseType': 'pushUp',
        'pushUps': 30,
        'reps': 30,
        'timestamp': now.subtract(const Duration(days: 20)).toIso8601String(),
      },
      {
        'exerciseType': 'squat',
        'pushUps': 0,
        'reps': 100,
        'timestamp': now.toIso8601String(),
      },
    ];

    expect(ChallengeService.calculateProgress(challenge, sessions), 40);
  });

  test('calculates plank progress in seconds', () {
    const challenge = ChallengeDefinition(
      id: 'test-plank',
      title: 'Test Plank',
      description: '',
      exerciseType: 'plank',
      target: 300,
      unit: 'detik',
      days: 7,
    );
    final now = DateTime.now();

    final sessions = <Map<String, dynamic>>[
      {
        'exerciseType': 'plank',
        'holdSeconds': 120,
        'timestamp': now.toIso8601String(),
      },
      {
        'exerciseType': 'plank',
        'holdSeconds': 90,
        'timestamp': now.subtract(const Duration(days: 2)).toIso8601String(),
      },
    ];

    expect(ChallengeService.calculateProgress(challenge, sessions), 210);
  });
}
