import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/workout_plan.dart';

class AppDatabase {
  static SupabaseClient get _client => Supabase.instance.client;
  static User? get currentUser => _client.auth.currentUser;
  static const _workoutPlanKey = 'pushx_workout_plan';

  static WorkoutPlan? workoutPlanFor(User user) =>
      WorkoutPlan.fromMetadata(user.userMetadata?[_workoutPlanKey]);

  static Future<void> saveWorkoutPlan(String userId, WorkoutPlan plan) async {
    if (currentUser?.id != userId) {
      throw StateError('Sign in again to save your workout plan.');
    }
    await _client.auth.updateUser(
      UserAttributes(data: {_workoutPlanKey: plan.toMetadata()}),
    );
  }

  static Stream<Map<String, dynamic>?> watchProfile(String userId) {
    return _client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((rows) => rows.isEmpty ? null : _profileFromRow(rows.first));
  }

  static Future<Map<String, dynamic>?> loadProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : _profileFromRow(row);
  }

  static Future<void> ensureProfile(User user) async {
    await _client.from('profiles').insert({
      'id': user.id,
      'name': user.userMetadata?['name'] ?? 'User',
    });
  }

  static Stream<List<Map<String, dynamic>>> watchSessions(
    String userId, {
    int? limit,
  }) {
    var query = _client
        .from('workout_sessions')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('timestamp', ascending: false);
    if (limit != null) query = query.limit(limit);
    return query.map((rows) => rows.map(_sessionFromRow).toList());
  }

  static Future<List<Map<String, dynamic>>> loadSessions(String userId) async {
    final rows = await _client
        .from('workout_sessions')
        .select()
        .eq('user_id', userId)
        .order('timestamp', ascending: false);
    return rows.map(_sessionFromRow).toList();
  }

  static Stream<Map<String, dynamic>?> watchBodyMetrics(String userId) {
    return _client
        .from('body_metrics')
        .stream(primaryKey: ['user_id'])
        .eq('user_id', userId)
        .map((rows) => rows.isEmpty ? null : _metricsFromRow(rows.first));
  }

  static Stream<List<Map<String, dynamic>>> watchWeightLogs(String userId) {
    return _client
        .from('weight_logs')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('timestamp', ascending: false)
        .limit(30)
        .map((rows) => rows.map(_weightLogFromRow).toList());
  }

  static Future<void> saveBodyMetrics({
    required double weight,
    required double height,
    required double target,
    required double goalStart,
  }) async {
    await _client.rpc(
      'save_body_metrics',
      params: {
        'current_weight': weight,
        'height': height,
        'target_weight': target,
        'goal_start': goalStart,
      },
    );
  }

  /// Saves a finished session exactly once and returns true when it was
  /// newly stored (false when [sessionId] was already saved, e.g. on retry).
  ///
  /// Uses the `record_workout_session` RPC, which inserts the row and updates
  /// profile totals in one transaction. If that function has not been deployed
  /// yet, falls back to an idempotent insert plus the older per-rep total RPC.
  static Future<bool> recordWorkoutSession({
    required String sessionId,
    required String exerciseType,
    required int reps,
    required int holdSeconds,
    required int durationSeconds,
  }) async {
    try {
      final result = await _client.rpc(
        'record_workout_session',
        params: {
          'p_session_id': sessionId,
          'p_exercise_type': exerciseType,
          'p_reps': reps,
          'p_hold_seconds': holdSeconds,
          'p_duration_seconds': durationSeconds,
        },
      );
      return result == true;
    } on PostgrestException catch (error) {
      // PGRST202: function not found in the schema cache (not migrated yet).
      if (error.code != 'PGRST202') rethrow;
    }
    return _recordWorkoutSessionLegacy(
      sessionId: sessionId,
      exerciseType: exerciseType,
      reps: reps,
      holdSeconds: holdSeconds,
      durationSeconds: durationSeconds,
    );
  }

  static Future<bool> _recordWorkoutSessionLegacy({
    required String sessionId,
    required String exerciseType,
    required int reps,
    required int holdSeconds,
    required int durationSeconds,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in to save your workout.');
    final isPlank = exerciseType == 'plank';
    final inserted = await _client
        .from('workout_sessions')
        .upsert(
          {
            'id': sessionId,
            'user_id': user.id,
            'exercise_type': exerciseType,
            'push_ups': exerciseType == 'pushUp' ? reps : 0,
            'pull_ups': exerciseType == 'pullUp' ? reps : 0,
            'reps': isPlank ? 0 : reps,
            'hold_seconds': isPlank ? holdSeconds : 0,
            'duration': '${durationSeconds ~/ 60}m ${durationSeconds % 60}s',
            'duration_seconds': durationSeconds,
          },
          onConflict: 'id',
          ignoreDuplicates: true,
        )
        .select('id');
    if (inserted.isEmpty) return false;
    if (exerciseType == 'pushUp' || exerciseType == 'pullUp') {
      for (var i = 0; i < reps; i++) {
        await _client.rpc(
          'increment_exercise_total',
          params: {'exercise_type': exerciseType},
        );
      }
    }
    return true;
  }

  static Future<void> updateProfile(
    String userId,
    Map<String, dynamic> values,
  ) async {
    await _client.from('profiles').update(values).eq('id', userId);
  }

  static Future<List<Map<String, dynamic>>> getLeaderboard(
    DateTime? startTime,
  ) async {
    final rows = await _client.rpc(
      'get_pushup_leaderboard',
      params: {'start_time': startTime?.toUtc().toIso8601String()},
    );
    return (rows as List)
        .map(
          (row) => {
            'userId': row['user_id'] as String,
            'name': row['name'] as String? ?? 'Unknown',
            'pushUps': (row['push_ups'] as num?)?.toInt() ?? 0,
          },
        )
        .toList();
  }

  static Map<String, dynamic> _profileFromRow(Map<String, dynamic> row) => {
    'id': row['id'],
    'name': row['name'],
    'totalPushUps': row['total_push_ups'],
    'totalPullUps': row['total_pull_ups'],
    'achievements': row['achievements'],
    'dailyGoal': row['daily_goal'],
    'weeklyGoal': row['weekly_goal'],
    'createdAt': row['created_at'],
  };

  static Map<String, dynamic> _sessionFromRow(Map<String, dynamic> row) => {
    'id': row['id'],
    'userId': row['user_id'],
    'exerciseType': row['exercise_type'],
    'pushUps': row['push_ups'],
    'pullUps': row['pull_ups'],
    'reps': row['reps'],
    'holdSeconds': row['hold_seconds'],
    'duration': row['duration'],
    'durationSeconds': row['duration_seconds'],
    'timestamp': row['timestamp'],
  };

  static Map<String, dynamic> _metricsFromRow(Map<String, dynamic> row) => {
    'currentWeightKg': row['current_weight_kg'],
    'heightCm': row['height_cm'],
    'targetWeightKg': row['target_weight_kg'],
    'weightGoalStartKg': row['goal_start_kg'],
    'weightUpdatedAt': row['updated_at'],
  };

  static Map<String, dynamic> _weightLogFromRow(Map<String, dynamic> row) => {
    'id': row['id'],
    'weightKg': row['weight_kg'],
    'timestamp': row['timestamp'],
  };
}

DateTime? parseDatabaseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
