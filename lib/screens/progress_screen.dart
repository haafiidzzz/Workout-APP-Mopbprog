import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../utils/app_colors.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  String? _userId;
  Stream<Map<String, dynamic>?>? _metricsStream;
  Stream<List<Map<String, dynamic>>>? _sessionsStream;
  Stream<List<Map<String, dynamic>>>? _weightLogsStream;

  @override
  void initState() {
    super.initState();
    _userId = AppDatabase.currentUser?.id;
    if (_userId case final userId?) {
      _metricsStream = AppDatabase.watchBodyMetrics(userId);
      _sessionsStream = AppDatabase.watchSessions(userId, limit: 100);
      _weightLogsStream = AppDatabase.watchWeightLogs(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    final metricsStream = _metricsStream;
    final sessionsStream = _sessionsStream;
    final weightLogsStream = _weightLogsStream;

    if (userId == null ||
        metricsStream == null ||
        sessionsStream == null ||
        weightLogsStream == null) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: Center(
          child: Text(
            'Sign in to view your progress.',
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: metricsStream,
          builder: (context, metricsSnapshot) {
            if (metricsSnapshot.hasError) {
              return _buildError(
                context,
                'Could not load your body stats: ${metricsSnapshot.error}',
              );
            }
            if (metricsSnapshot.connectionState == ConnectionState.waiting) {
              return _buildLoading(context);
            }

            final metrics = metricsSnapshot.data ?? {};
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: sessionsStream,
              builder: (context, sessionsSnapshot) {
                if (sessionsSnapshot.hasError) {
                  return _buildError(
                    context,
                    'Could not load workout sessions: ${sessionsSnapshot.error}',
                  );
                }
                if (sessionsSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return _buildLoading(context);
                }

                final sessions = sessionsSnapshot.data ?? [];
                return ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
                  children: [
                    Text(
                      'Your Progress',
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Track your workouts and body-weight goal.',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildBodyGoalCard(context, metrics, weightLogsStream),
                    const SizedBox(height: 20),
                    _buildWorkoutProgress(context, sessions),
                    const SizedBox(height: 20),
                    _buildRecentWorkouts(context, sessions),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBodyGoalCard(
    BuildContext context,
    Map<String, dynamic> userData,
    Stream<List<Map<String, dynamic>>> weightLogsStream,
  ) {
    final currentWeight = _number(userData['currentWeightKg']);
    final heightCm = _number(userData['heightCm']);
    final targetWeight = _number(userData['targetWeightKg']);
    final startWeight = _number(userData['weightGoalStartKg']);
    final hasMetrics =
        currentWeight != null && heightCm != null && targetWeight != null;

    return _ProgressCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.monitor_weight_outlined, AppColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Weight goal',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: hasMetrics ? 'Update body stats' : 'Set body stats',
                onPressed: () => _showBodyMetricsDialog(userData),
                icon: Icon(
                  hasMetrics ? Icons.edit_outlined : Icons.add_circle_outline,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasMetrics)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add your weight, height, and target weight to start tracking.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _primaryButton(
                  'Set up weight goal',
                  () => _showBodyMetricsDialog(userData),
                ),
              ],
            )
          else ...[
            _buildWeightSummary(
              context,
              currentWeight,
              heightCm,
              targetWeight,
              startWeight ?? currentWeight,
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: weightLogsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    'Could not load weight history: ${snapshot.error}',
                    style: const TextStyle(color: AppColors.red),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator(color: AppColors.green);
                }
                final logs = snapshot.data ?? [];
                return _buildWeightHistory(context, logs);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeightSummary(
    BuildContext context,
    double currentWeight,
    double heightCm,
    double targetWeight,
    double startWeight,
  ) {
    final totalToLose = startWeight - targetWeight;
    final lost = startWeight - currentWeight;
    final progress = totalToLose > 0
        ? (lost / totalToLose).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final bmi = currentWeight / ((heightCm / 100) * (heightCm / 100));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _metricValue(
                context,
                'Current',
                '${currentWeight.toStringAsFixed(1)} kg',
              ),
            ),
            Expanded(
              child: _metricValue(
                context,
                'Target',
                '${targetWeight.toStringAsFixed(1)} kg',
              ),
            ),
            Expanded(
              child: _metricValue(
                context,
                'Height',
                '${heightCm.toStringAsFixed(0)} cm',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 12,
            backgroundColor: AppColors.cardBorder(context),
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          totalToLose > 0
              ? '${(progress * 100).round()}% toward goal · ${(currentWeight - targetWeight).clamp(0, double.infinity).toStringAsFixed(1)} kg to go'
              : 'Your target should be lower than your starting weight to track weight loss.',
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.inputBackground(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.insights_rounded, color: AppColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Estimated BMI: ${bmi.toStringAsFixed(1)} · informational only',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _showBodyMetricsDialog({
              'currentWeightKg': currentWeight,
              'heightCm': heightCm,
              'targetWeightKg': targetWeight,
              'weightGoalStartKg': startWeight,
            }),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Log current weight'),
          ),
        ),
      ],
    );
  }

  Widget _buildWeightHistory(
    BuildContext context,
    List<Map<String, dynamic>> logs,
  ) {
    if (logs.isEmpty) {
      return Text(
        'Weight measurements will appear here.',
        style: TextStyle(color: AppColors.secondaryText(context)),
      );
    }

    final points = logs.reversed
        .map((log) => _number(log['weightKg']))
        .whereType<double>()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Weight history',
          style: TextStyle(
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        if (points.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: LineChart(
              LineChartData(
                minY: points.reduce((a, b) => a < b ? a : b) - 1,
                maxY: points.reduce((a, b) => a > b ? a : b) + 1,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.cardBorder(context),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: const FlTitlesData(
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    color: AppColors.green,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    spots: [
                      for (var i = 0; i < points.length; i++)
                        FlSpot(i.toDouble(), points[i]),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        ...logs.take(3).map((log) {
          final data = log;
          final weight = _number(data['weightKg']);
          final timestamp = parseDatabaseDate(data['timestamp']);
          if (weight == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 8, color: AppColors.green),
                const SizedBox(width: 8),
                Text(
                  '${weight.toStringAsFixed(1)} kg',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  timestamp == null ? 'Just now' : _formatDate(timestamp),
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildWorkoutProgress(
    BuildContext context,
    List<Map<String, dynamic>> sessions,
  ) {
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final weekStart = dayStart.subtract(const Duration(days: 6));
    var todayReps = 0;
    var todaySessions = 0;
    var weekReps = 0;
    var weekSessions = 0;

    for (final session in sessions) {
      final data = session;
      final timestamp = parseDatabaseDate(data['timestamp']);
      if (timestamp == null) continue;

      final reps = _sessionReps(data);
      if (!timestamp.isBefore(dayStart)) {
        todayReps += reps;
        todaySessions++;
      }
      if (!timestamp.isBefore(weekStart)) {
        weekReps += reps;
        weekSessions++;
      }
    }

    return _ProgressCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.fitness_center_rounded, AppColors.green),
              const SizedBox(width: 12),
              Text(
                'Workout activity',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _activityStat(
                  context,
                  'Today',
                  '$todayReps reps',
                  '$todaySessions sessions',
                  Icons.today_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _activityStat(
                  context,
                  'Last 7 days',
                  '$weekReps reps',
                  '$weekSessions sessions',
                  Icons.date_range_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentWorkouts(
    BuildContext context,
    List<Map<String, dynamic>> sessions,
  ) {
    return _ProgressCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent workouts',
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          if (sessions.isEmpty)
            Text(
              'No workout logged yet. Start a session to see your progress.',
              style: TextStyle(color: AppColors.secondaryText(context)),
            )
          else
            ...sessions.take(5).map((session) {
              final data = session;
              final pushUps = _integer(data['pushUps']);
              final pullUps = _integer(data['pullUps']);
              final exercise = switch (data['exerciseType']) {
                'pushUp' => 'Push-up',
                'pullUp' => 'Pull-up',
                'sitUp' => 'Sit Up',
                'squat' => 'Squat',
                'plank' => 'Plank',
                _ => 'Workout',
              };
              final reps = _sessionReps(data);
              final holdSeconds = _integer(data['holdSeconds']);
              final timestamp = parseDatabaseDate(data['timestamp']);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _iconBadge(
                  data['exerciseType'] == 'plank'
                      ? Icons.timer_outlined
                      : Icons.fitness_center_rounded,
                  AppColors.blue,
                ),
                title: Text(
                  exercise,
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  timestamp == null
                      ? 'Date unavailable'
                      : _formatDate(timestamp),
                  style: TextStyle(color: AppColors.secondaryText(context)),
                ),
                trailing: Text(
                  data['exerciseType'] == 'plank'
                      ? '$holdSeconds sec hold'
                      : (data['exerciseType'] == null && pullUps > 0
                            ? '$pushUps push-ups · $pullUps pull-ups'
                            : '$reps reps'),
                  style: const TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _showBodyMetricsDialog(Map<String, dynamic> userData) async {
    final weightController = TextEditingController(
      text: _number(userData['currentWeightKg'])?.toStringAsFixed(1) ?? '',
    );
    final heightController = TextEditingController(
      text: _number(userData['heightCm'])?.toStringAsFixed(0) ?? '',
    );
    final targetController = TextEditingController(
      text: _number(userData['targetWeightKg'])?.toStringAsFixed(1) ?? '',
    );
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var saving = false;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: AppColors.cardBackground(context),
            title: Text(
              'Body & weight goal',
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _numberField(
                      context,
                      controller: weightController,
                      label: 'Current weight (kg)',
                      min: 30,
                      max: 300,
                    ),
                    const SizedBox(height: 12),
                    _numberField(
                      context,
                      controller: heightController,
                      label: 'Height (cm)',
                      min: 100,
                      max: 250,
                    ),
                    const SizedBox(height: 12),
                    _numberField(
                      context,
                      controller: targetController,
                      label: 'Target weight (kg)',
                      min: 30,
                      max: 300,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Weight values are saved to your private account and used only to show your progress.',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final weight = double.parse(
                          weightController.text.trim(),
                        );
                        final height = double.parse(
                          heightController.text.trim(),
                        );
                        final target = double.parse(
                          targetController.text.trim(),
                        );
                        if (target >= weight) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Target weight must be lower than current weight.',
                              ),
                            ),
                          );
                          return;
                        }

                        setDialogState(() => saving = true);
                        try {
                          await _saveBodyMetrics(
                            userData,
                            weight: weight,
                            height: height,
                            target: target,
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                        } catch (error) {
                          setDialogState(() => saving = false);
                          if (dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Could not save body stats: $error',
                                ),
                              ),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save'),
              ),
            ],
          ),
        );
      },
    );

    weightController.dispose();
    heightController.dispose();
    targetController.dispose();
  }

  Future<void> _saveBodyMetrics(
    Map<String, dynamic> oldData, {
    required double weight,
    required double height,
    required double target,
  }) async {
    final oldTarget = _number(oldData['targetWeightKg']);
    final oldStart = _number(oldData['weightGoalStartKg']);
    final goalStart = oldStart == null || oldTarget != target
        ? weight
        : oldStart;
    await AppDatabase.saveBodyMetrics(
      weight: weight,
      height: height,
      target: target,
      goalStart: goalStart,
    );
  }

  Widget _numberField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required double min,
    required double max,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: TextStyle(color: AppColors.primaryText(context)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.secondaryText(context)),
        filled: true,
        fillColor: AppColors.inputBackground(context),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (value) {
        final number = double.tryParse(value?.trim() ?? '');
        if (number == null || !number.isFinite) return 'Enter a valid number';
        if (number < min || number > max) {
          return 'Use a value between $min and $max';
        }
        return null;
      },
    );
  }

  Widget _activityStat(
    BuildContext context,
    String title,
    String reps,
    String sessions,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.inputBackground(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.green),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            reps,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            sessions,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricValue(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  Widget _iconBadge(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }

  Widget _primaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
        ),
        child: Text(label),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(color: AppColors.primaryText(context)),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.red),
        ),
      ),
    );
  }

  int _sessionReps(Map<String, dynamic> data) {
    final reps = _integer(data['reps']);
    return reps > 0
        ? reps
        : _integer(data['pushUps']) + _integer(data['pullUps']);
  }

  int _integer(Object? value) => value is num ? value.toInt() : 0;

  double? _number(Object? value) => value is num ? value.toDouble() : null;

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: child,
    );
  }
}
