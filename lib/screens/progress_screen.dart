import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/skeleton.dart';
import '../utils/workout_session_summary.dart';
import 'bmi_calculator_screen.dart';
import 'progress_activity.dart';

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
      _sessionsStream = AppDatabase.watchSessions(userId);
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
            final Widget child;
            if (metricsSnapshot.hasError) {
              child = _buildError(
                context,
                'Could not load your body stats: ${metricsSnapshot.error}',
                key: const ValueKey('metrics-error'),
              );
            } else if (metricsSnapshot.connectionState ==
                ConnectionState.waiting) {
              child = _buildLoading();
            } else {
              final metrics = metricsSnapshot.data ?? {};
              child = StreamBuilder<List<Map<String, dynamic>>>(
                key: const ValueKey('metrics-content'),
                stream: sessionsStream,
                builder: (context, sessionsSnapshot) {
                  final Widget content;
                  if (sessionsSnapshot.hasError) {
                    content = _buildError(
                      context,
                      'Could not load workout sessions: ${sessionsSnapshot.error}',
                      key: const ValueKey('sessions-error'),
                    );
                  } else if (sessionsSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    content = _buildLoading();
                  } else {
                    final sessions = sessionsSnapshot.data ?? [];
                    content = _buildContent(
                      context,
                      metrics,
                      sessions,
                      weightLogsStream,
                    );
                  }
                  return _stateSwitcher(context, content);
                },
              );
            }
            return _stateSwitcher(context, child);
          },
        ),
      ),
    );
  }

  Widget _stateSwitcher(BuildContext context, Widget child) {
    return AnimatedSwitcher(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: AppMotion.fadeThrough,
      layoutBuilder: AppMotion.topLayout,
      child: child,
    );
  }

  Widget _buildContent(
    BuildContext context,
    Map<String, dynamic> metrics,
    List<Map<String, dynamic>> sessions,
    Stream<List<Map<String, dynamic>>> weightLogsStream,
  ) {
    // A Column (instead of a lazy ListView) keeps every section mounted, so
    // the one-shot entrance animations do not replay while scrolling.
    return SingleChildScrollView(
      key: const ValueKey('sessions-content'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FadeSlideIn(
            child: _WorkoutProgressInsights(
              sessions: sessions.map(WorkoutSessionSummary.fromMap).toList(),
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            child: ProgressActivity(
              sessions: sessions.map(WorkoutSessionSummary.fromMap).toList(),
            ),
          ),
          const SizedBox(height: 16),
          _buildBmiLink(context, metrics),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: AppMotion.staggerDelay(1),
            child: _buildBodyGoalCard(context, metrics, weightLogsStream),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: AppMotion.staggerDelay(2),
            child: _buildRecentWorkouts(context, sessions),
          ),
        ],
      ),
    );
  }

  Widget _buildBmiLink(BuildContext context, Map<String, dynamic> metrics) {
    return Material(
      color: AppColors.cardBackground(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.cardBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: _iconBadge(Icons.monitor_weight_outlined, AppColors.green),
        title: const Text(
          'BMI Calculator',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: const Text('Calculate with your height and weight'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => BmiCalculatorScreen(
              initialWeight: _number(metrics['currentWeightKg']),
              initialHeight: _number(metrics['heightCm']),
              onSave: (weight, height) async {
                final target = _number(metrics['targetWeightKg']);
                if (target == null) {
                  return _showBodyMetricsDialog(
                    metrics,
                    initialWeight: weight,
                    initialHeight: height,
                  );
                }
                await _saveBodyMetrics(
                  metrics,
                  weight: weight,
                  height: height,
                  target: target,
                );
                return true;
              },
            ),
          ),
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
              PressableScale(
                child: IconButton(
                  tooltip: hasMetrics ? 'Update body stats' : 'Set body stats',
                  onPressed: () => _showBodyMetricsDialog(userData),
                  icon: AnimatedSwitcher(
                    duration: AppMotion.reduced(context)
                        ? Duration.zero
                        : AppMotion.fast,
                    child: Icon(
                      hasMetrics
                          ? Icons.edit_outlined
                          : Icons.add_circle_outline,
                      key: ValueKey(hasMetrics),
                      color: AppColors.green,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : AppMotion.medium,
            curve: AppMotion.standard,
            alignment: Alignment.topCenter,
            child: _stateSwitcher(
              context,
              !hasMetrics
                  ? Column(
                      key: const ValueKey('metrics-empty'),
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
                  : Column(
                      key: const ValueKey('metrics-summary'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                            final Widget child;
                            if (snapshot.hasError) {
                              child = Text(
                                'Could not load weight history: ${snapshot.error}',
                                key: const ValueKey('logs-error'),
                                style: const TextStyle(color: AppColors.red),
                              );
                            } else if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              child = const SkeletonLoading(
                                key: ValueKey('logs-loading'),
                                label: 'Loading weight history',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SkeletonBlock(width: 116, height: 16),
                                    SizedBox(height: 12),
                                    SkeletonChart(),
                                  ],
                                ),
                              );
                            } else {
                              final logs = snapshot.data ?? [];
                              child = KeyedSubtree(
                                key: ValueKey(
                                  logs.isEmpty ? 'logs-empty' : 'logs-content',
                                ),
                                child: _buildWeightHistory(context, logs),
                              );
                            }
                            return AnimatedSize(
                              duration: AppMotion.reduced(context)
                                  ? Duration.zero
                                  : AppMotion.medium,
                              curve: AppMotion.standard,
                              alignment: Alignment.topCenter,
                              child: _stateSwitcher(context, child),
                            );
                          },
                        ),
                      ],
                    ),
            ),
          ),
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
                currentWeight,
                (value) => '${value.toStringAsFixed(1)} kg',
              ),
            ),
            Expanded(
              child: _metricValue(
                context,
                'Target',
                targetWeight,
                (value) => '${value.toStringAsFixed(1)} kg',
              ),
            ),
            Expanded(
              child: _metricValue(
                context,
                'Height',
                heightCm,
                (value) => '${value.toStringAsFixed(0)} cm',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: progress),
          duration: AppMotion.reduced(context)
              ? Duration.zero
              : const Duration(milliseconds: 900),
          curve: AppMotion.enter,
          builder: (context, animatedProgress, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: animatedProgress,
                    minHeight: 12,
                    backgroundColor: AppColors.cardBorder(context),
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  totalToLose > 0
                      ? '${(animatedProgress * 100).round()}% toward goal · ${(currentWeight - targetWeight).clamp(0, double.infinity).toStringAsFixed(1)} kg to go'
                      : 'Your target should be lower than your starting weight to track weight loss.',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 13,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: PressableScale(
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
        ...logs.take(3).toList().asMap().entries.map((entry) {
          final data = entry.value;
          final weight = _number(data['weightKg']);
          final timestamp = parseDatabaseDate(data['timestamp']);
          if (weight == null) return const SizedBox.shrink();
          return FadeSlideIn(
            // Keyed by log id so a newly logged weight slides in on top while
            // existing rows keep their state.
            key: ValueKey(data['id'] ?? 'log-${entry.key}'),
            delay: AppMotion.staggerDelay(entry.key),
            offsetY: 8,
            child: Padding(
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
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRecentWorkouts(
    BuildContext context,
    List<Map<String, dynamic>> sessions,
  ) {
    return _ProgressCard(
      child: AnimatedSize(
        duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.standard,
        alignment: Alignment.topCenter,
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
              ...sessions.take(5).toList().asMap().entries.map((entry) {
                final summary = WorkoutSessionSummary.fromMap(entry.value);
                final timestamp = summary.timestamp;
                return FadeSlideIn(
                  // Keyed by session id so a newly saved workout slides in while
                  // the existing rows keep their state.
                  key: ValueKey(entry.value['id'] ?? 'session-${entry.key}'),
                  delay: AppMotion.staggerDelay(entry.key),
                  offsetY: 10,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _iconBadge(summary.icon, summary.color),
                    title: Text(
                      summary.label,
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
                      summary.resultText,
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<bool> _showBodyMetricsDialog(
    Map<String, dynamic> userData, {
    double? initialWeight,
    double? initialHeight,
  }) async {
    final weightController = TextEditingController(
      text:
          (initialWeight ?? _number(userData['currentWeightKg']))
              ?.toStringAsFixed(1) ??
          '',
    );
    final heightController = TextEditingController(
      text:
          initialHeight?.toString() ??
          _number(userData['heightCm'])?.toStringAsFixed(0) ??
          '',
    );
    final targetController = TextEditingController(
      text: _number(userData['targetWeightKg'])?.toStringAsFixed(1) ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final navigator = Navigator.of(context, rootNavigator: true);
    final dialog = DialogRoute<bool>(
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
                            Navigator.pop(dialogContext, true);
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() => saving = false);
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

    final saved = await navigator.push(dialog);
    await dialog.completed;
    weightController.dispose();
    heightController.dispose();
    targetController.dispose();
    return saved == true;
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

  Widget _metricValue(
    BuildContext context,
    String label,
    double value,
    String Function(double value) format,
  ) {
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
        // Tweens the decimal value; the settled text matches [format] exactly.
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value),
          duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.slow,
          curve: AppMotion.enter,
          builder: (context, animated, _) => Text(
            format(animated),
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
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
    return PressableScale(
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
          ),
          child: Text(label),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return SkeletonLoading(
      key: const ValueKey('progress-loading'),
      label: 'Loading your progress',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
        children: const [
          Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBlock(width: 184, height: 34),
          ),
          SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBlock(width: 232, height: 18),
          ),
          SizedBox(height: 24),
          SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBlock(width: 132, height: 22),
                SizedBox(height: 16),
                SkeletonStats(count: 3),
                SizedBox(height: 16),
                SkeletonBlock(height: 10),
              ],
            ),
          ),
          SizedBox(height: 20),
          SkeletonCard(child: SkeletonChart()),
          SizedBox(height: 20),
          SkeletonRows(count: 2),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, String message, {Key? key}) {
    return Center(
      key: key,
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

  double? _number(Object? value) => value is num ? value.toDouble() : null;

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

class _WorkoutProgressInsights extends StatefulWidget {
  const _WorkoutProgressInsights({required this.sessions});

  final List<WorkoutSessionSummary> sessions;

  @override
  State<_WorkoutProgressInsights> createState() =>
      _WorkoutProgressInsightsState();
}

class _WorkoutProgressInsightsState extends State<_WorkoutProgressInsights> {
  String _exercise = 'all';
  String _measure = 'reps';

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  @override
  Widget build(BuildContext context) {
    final now = _day(DateTime.now());
    final datedSessions = widget.sessions
        .where((session) => session.timestamp != null)
        .toList();
    final activeDays = datedSessions
        .map((session) => _day(session.timestamp!))
        .where((day) => !day.isAfter(now))
        .toSet();
    final currentStreak = _streak(activeDays, now);
    final longestStreak = _longestStreak(activeDays);
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final weekSessions = datedSessions.where((session) {
      final date = _day(session.timestamp!);
      return !date.isBefore(weekStart) &&
          !date.isAfter(now) &&
          date.isBefore(weekEnd);
    }).toList();
    final thisWeekDays = weekSessions
        .map((session) => _day(session.timestamp!))
        .toSet()
        .length;
    final filtered = weekSessions.where((session) {
      return _exercise == 'all' || session.kind.dbValue == _exercise;
    }).toList();
    final values = List<double>.filled(7, 0);
    for (final session in filtered) {
      final dayIndex = _day(session.timestamp!).difference(weekStart).inDays;
      if (dayIndex < 0 || dayIndex >= 7) continue;
      final value = _measure == 'reps'
          ? session.reps.toDouble()
          : session.durationSeconds.toDouble() / 60;
      values[dayIndex] += value;
    }
    final weeklyTotal = values.fold<double>(0, (sum, value) => sum + value);
    final maxY = values.fold<double>(
      1,
      (max, value) => value > max ? value : max,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _badge(context, Icons.insights_rounded, AppColors.green),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Konsistensi & volume',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _streakMetric(
                  context,
                  'Streak saat ini',
                  '$currentStreak hari',
                ),
              ),
              Expanded(
                child: _streakMetric(
                  context,
                  'Rekor streak',
                  '$longestStreak hari',
                ),
              ),
              Expanded(
                child: _streakMetric(
                  context,
                  'Hari latihan',
                  '$thisWeekDays minggu ini',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _exercise,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Latihan'),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('Semua')),
                    for (final kind in WorkoutKind.values)
                      DropdownMenuItem(
                        value: kind.dbValue,
                        child: Text(kind.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _exercise = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _measure,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Volume'),
                  items: const [
                    DropdownMenuItem(value: 'reps', child: Text('Repetisi')),
                    DropdownMenuItem(
                      value: 'duration',
                      child: Text('Durasi (menit)'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _measure = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _measure == 'reps'
                ? '${weeklyTotal.round()} repetisi minggu ini'
                : '${weeklyTotal.toStringAsFixed(1)} menit latihan minggu ini',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 170,
            child: BarChart(
              BarChartData(
                maxY: maxY * 1.2,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(enabled: true),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.cardBorder(context),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index > 6)
                          return const SizedBox.shrink();
                        const days = [
                          'Sen',
                          'Sel',
                          'Rab',
                          'Kam',
                          'Jum',
                          'Sab',
                          'Min',
                        ];
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            days[index],
                            style: TextStyle(
                              color: AppColors.tertiaryText(context),
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var index = 0; index < values.length; index++)
                    BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: values[index],
                          width: 18,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          color: index == now.weekday - 1
                              ? AppColors.green
                              : AppColors.blue.withValues(alpha: 0.78),
                        ),
                      ],
                    ),
                ],
              ),
              swapAnimationDuration: AppMotion.reduced(context)
                  ? Duration.zero
                  : AppMotion.medium,
            ),
          ),
          if (activeDays.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Selesaikan workout pertama untuk mulai membangun streak.',
                style: TextStyle(
                  color: AppColors.tertiaryText(context),
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _streak(Set<DateTime> activeDays, DateTime today) {
    var cursor = activeDays.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    if (!activeDays.contains(cursor)) return 0;
    var count = 0;
    while (activeDays.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  int _longestStreak(Set<DateTime> activeDays) {
    final days = activeDays.toList()..sort();
    var best = 0;
    var current = 0;
    DateTime? previous;
    for (final date in days) {
      current = previous != null && date.difference(previous).inDays == 1
          ? current + 1
          : 1;
      if (current > best) best = current;
      previous = date;
    }
    return best;
  }

  Widget _streakMetric(BuildContext context, String title, String value) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: AppColors.tertiaryText(context),
              fontSize: 10,
            ),
          ),
        ],
      );

  Widget _badge(BuildContext context, IconData icon, Color color) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: color, size: 23),
  );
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
