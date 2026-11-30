import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class AppDatabase {
  static SupabaseClient get _client => Supabase.instance.client;
  static User? get currentUser => _client.auth.currentUser;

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
      'username': defaultUsername(user.id),
    });
  }

  static String defaultUsername(String userId) {
    final id = userId.replaceAll('-', '').toLowerCase();
    return 'user_${id.substring(0, 12)}';
  }

  static Future<String> uploadProfileAvatar({
    required String userId,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  }) async {
    final safeExtension = extension.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(safeExtension)) {
      throw ArgumentError.value(
        extension,
        'extension',
        'Unsupported image type',
      );
    }

    final path =
        '$userId/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await _client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    await updateProfile(userId, {'avatar_path': path});
    return path;
  }

  static Future<String> createAvatarSignedUrl(String path) {
    return _client.storage.from('avatars').createSignedUrl(path, 3600);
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

  static Future<void> saveWorkoutSession({
    required String userId,
    required String exerciseType,
    required int pushUps,
    required int pullUps,
    int? reps,
    int holdSeconds = 0,
    required String duration,
    required int durationSeconds,
  }) async {
    await _client.from('workout_sessions').insert({
      'user_id': userId,
      'exercise_type': exerciseType,
      'push_ups': pushUps,
      'pull_ups': pullUps,
      'reps': reps ?? pushUps + pullUps,
      'hold_seconds': holdSeconds,
      'duration': duration,
      'duration_seconds': durationSeconds,
    });
  }

  static Future<void> incrementExerciseTotal({required bool pullUp}) async {
    await _client.rpc(
      'increment_exercise_total',
      params: {'exercise_type': pullUp ? 'pullUp' : 'pushUp'},
    );
  }

  static Future<void> updateProfile(
    String userId,
    Map<String, dynamic> values,
  ) async {
    await _client.from('profiles').update(values).eq('id', userId);
  }

  static Future<List<Map<String, dynamic>>> getLeaderboard(
    DateTime? startTime, {
    String exerciseType = 'pushUp',
  }) async {
    final rows = await _client.rpc(
      'get_exercise_leaderboard',
      params: {
        'selected_start_time': startTime?.toUtc().toIso8601String(),
        'selected_exercise_type': exerciseType,
      },
    );
    return (rows as List)
        .map(
          (row) => {
            'userId': row['user_id'] as String,
            'name': '@${row['name'] as String? ?? 'unknown'}',
            'value': (row['value'] as num?)?.toInt() ?? 0,
            'exerciseType': exerciseType,
          },
        )
        .toList();
  }

  static Map<String, dynamic> _profileFromRow(Map<String, dynamic> row) => {
    'id': row['id'],
    'name': row['name'],
    'username': row['username'],
    'avatarPath': row['avatar_path'],
    'fitnessGoal': row['fitness_goal'],
    'totalPushUps': row['total_push_ups'],
    'totalPullUps': row['total_pull_ups'],
    'achievements': row['achievements'],
    'dailyGoal': row['daily_goal'],
    'weeklyGoal': row['weekly_goal'],
    'weeklyWorkoutGoal': row['weekly_workout_goal'],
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
