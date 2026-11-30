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
  Stream<Map<String, dynamic>?>? _profileStream;
  Stream<List<Map<String, dynamic>>>? _sessionsStream;
  late DateTime _displayedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _displayedMonth = DateTime(today.year, today.month);
    _selectedDate = today;
    _userId = AppDatabase.currentUser?.id;
    if (_userId case final userId?) {
      _profileStream = AppDatabase.watchProfile(userId);
      _sessionsStream = AppDatabase.watchSessions(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;
    final profileStream = _profileStream;
    final sessionsStream = _sessionsStream;

    if (userId == null || profileStream == null || sessionsStream == null) {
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
          stream: profileStream,
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return _buildError(
                context,
                'Could not load your workout goal: ${profileSnapshot.error}',
              );
            }
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return _buildLoading(context);
            }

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

                final profile = profileSnapshot.data ?? const {};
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
                      'Track your workout consistency and activity.',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildWorkoutGoalCard(context, profile, sessions),
                    const SizedBox(height: 20),
                    _buildWorkoutCalendar(context, sessions),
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

  Widget _buildWorkoutGoalCard(
    BuildContext context,
    Map<String, dynamic> profile,
    List<Map<String, dynamic>> sessions,
  ) {
    final savedTarget = _integer(profile['weeklyWorkoutGoal']);
    final target = savedTarget >= 1 && savedTarget <= 7 ? savedTarget : 3;
    final activeDays = _trainingDaysThisWeek(sessions);
    final progress = (activeDays / target).clamp(0.0, 1.0).toDouble();
    final complete = activeDays >= target;

    return _ProgressCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.track_changes_rounded, AppColors.green),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Workout frequency goal',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Change weekly workout goal',
                onPressed: () => _showWorkoutGoalDialog(target),
                icon: const Icon(Icons.edit_outlined, color: AppColors.green),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'How many days do you want to work out each week?',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$activeDays',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 5),
                child: Text(
                  '/ $target days this week',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              if (complete)
                const Icon(Icons.check_circle_rounded, color: AppColors.green),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.inputBackground(context),
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            complete
                ? 'Weekly workout goal reached!'
                : 'Training days are counted once per day, from Monday.',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  int _trainingDaysThisWeek(List<Map<String, dynamic>> sessions) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final trainingDays = <DateTime>{};
    for (final session in sessions) {
      final timestamp = parseDatabaseDate(session['timestamp'])?.toLocal();
      if (timestamp == null) continue;
      final date = DateUtils.dateOnly(timestamp);
      if (!date.isBefore(weekStart) && !date.isAfter(today)) {
        trainingDays.add(date);
      }
    }
    return trainingDays.length;
  }

  Future<void> _showWorkoutGoalDialog(int currentTarget) async {
    final controller = TextEditingController(text: '$currentTarget');
    final formKey = GlobalKey<FormState>();
    final pageContext = context;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var saving = false;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: AppColors.cardBackground(dialogContext),
            title: Text(
              'Workout frequency goal',
              style: TextStyle(
                color: AppColors.primaryText(dialogContext),
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'How many times do you want to work out each week?',
                    style: TextStyle(
                      color: AppColors.secondaryText(dialogContext),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      color: AppColors.primaryText(dialogContext),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Days per week (1-7)',
                      filled: true,
                      fillColor: AppColors.inputBackground(dialogContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (value) {
                      final count = int.tryParse(value?.trim() ?? '');
                      if (count == null || count < 1 || count > 7) {
                        return 'Enter a number from 1 to 7';
                      }
                      return null;
                    },
                  ),
                ],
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
                        final user = AppDatabase.currentUser;
                        if (user == null) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                              content: Text('Sign in to update your goal.'),
                            ),
                          );
                          return;
                        }

                        setDialogState(() => saving = true);
                        try {
                          await AppDatabase.updateProfile(user.id, {
                            'weekly_workout_goal': int.parse(
                              controller.text.trim(),
                            ),
                          });
                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(pageContext).showSnackBar(
                            const SnackBar(
                              content: Text('Workout goal updated.'),
                            ),
                          );
                        } catch (error) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text('Could not update goal: $error'),
                            ),
                          );
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save'),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
  }

  Widget _buildWorkoutCalendar(
    BuildContext context,
    List<Map<String, dynamic>> sessions,
  ) {
    final monthStart = DateTime(_displayedMonth.year, _displayedMonth.month);
    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    final sessionsByDay = <int, List<Map<String, dynamic>>>{};
    for (final session in sessions) {
      final timestamp = parseDatabaseDate(session['timestamp'])?.toLocal();
      if (timestamp == null ||
          timestamp.year != monthStart.year ||
          timestamp.month != monthStart.month) {
        continue;
      }
      sessionsByDay.putIfAbsent(timestamp.day, () => []).add(session);
    }

    final monthSessions = sessionsByDay.values.fold<int>(
      0,
      (total, daySessions) => total + daySessions.length,
    );
    final selectedSessions =
        _selectedDate.year == monthStart.year &&
            _selectedDate.month == monthStart.month
        ? sessionsByDay[_selectedDate.day] ?? const <Map<String, dynamic>>[]
        : const <Map<String, dynamic>>[];

    return _ProgressCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.calendar_month_rounded, AppColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Workout calendar',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => setState(() {
                  _displayedMonth = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month - 1,
                  );
                  _selectedDate = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month,
                    1,
                  );
                }),
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.primaryText(context),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: _isCurrentMonth(_displayedMonth)
                    ? null
                    : () {
                        final nextMonth = DateTime(
                          _displayedMonth.year,
                          _displayedMonth.month + 1,
                        );
                        setState(() {
                          _displayedMonth = nextMonth;
                          _selectedDate = DateTime(
                            nextMonth.year,
                            nextMonth.month,
                            1,
                          );
                        });
                      },
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: _isCurrentMonth(_displayedMonth)
                      ? AppColors.cardBorder(context)
                      : AppColors.primaryText(context),
                ),
              ),
            ],
          ),
          Center(
            child: Text(
              _monthLabel(_displayedMonth),
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _monthStat(context, '${sessionsByDay.length}', 'Active days'),
              const SizedBox(width: 10),
              _monthStat(context, '$monthSessions', 'Sessions'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: monthStart.weekday - 1 + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 4,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              final day = index - (monthStart.weekday - 2);
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(monthStart.year, monthStart.month, day);
              final hasWorkout = sessionsByDay[day]?.isNotEmpty ?? false;
              final isSelected = DateUtils.isSameDay(date, _selectedDate);
              final isToday = DateUtils.isSameDay(date, DateTime.now());
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedDate = date),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.green
                        : hasWorkout
                        ? AppColors.green.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: isToday && !isSelected
                        ? Border.all(color: AppColors.green, width: 1.5)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.primaryText(context),
                          fontSize: 13,
                          fontWeight: hasWorkout || isSelected || isToday
                              ? FontWeight.w900
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: hasWorkout
                              ? (isSelected ? Colors.white : AppColors.green)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Text(
            _dateLabel(_selectedDate),
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (selectedSessions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No workout recorded for this date.',
                style: TextStyle(color: AppColors.secondaryText(context)),
              ),
            )
          else
            ...selectedSessions.map((session) {
              final summary = session['exerciseType'] == 'plank'
                  ? '${_integer(session['holdSeconds'])} sec hold'
                  : '${_sessionReps(session)} reps';
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: _iconBadge(
                  session['exerciseType'] == 'plank'
                      ? Icons.timer_outlined
                      : Icons.fitness_center_rounded,
                  AppColors.blue,
                ),
                title: Text(
                  _exerciseName(session['exerciseType']),
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: Text(
                  summary,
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

  Widget _monthStat(BuildContext context, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.inputBackground(context),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isCurrentMonth(DateTime month) {
    final now = DateTime.now();
    return month.year == now.year && month.month == now.month;
  }

  String _monthLabel(DateTime month) =>
      '${_monthName(month.month)} ${month.year}';

  String _monthName(int month) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month - 1];
  }

  String _dateLabel(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} '
        '${_monthName(date.month)} ${date.year}';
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
              final timestamp = parseDatabaseDate(session['timestamp']);
              final holdSeconds = _integer(session['holdSeconds']);
              final summary = session['exerciseType'] == 'plank'
                  ? '$holdSeconds sec hold'
                  : '${_sessionReps(session)} reps';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _iconBadge(
                  session['exerciseType'] == 'plank'
                      ? Icons.timer_outlined
                      : Icons.fitness_center_rounded,
                  AppColors.blue,
                ),
                title: Text(
                  _exerciseName(session['exerciseType']),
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
                  summary,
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

  String _exerciseName(Object? exerciseType) => switch (exerciseType) {
    'pushUp' => 'Push-up',
    'pullUp' => 'Pull-up',
    'sitUp' => 'Sit-up',
    'squat' => 'Squat',
    'plank' => 'Plank',
    _ => 'Workout',
  };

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
