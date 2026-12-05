import 'package:flutter/material.dart';
import '../services/app_database.dart';
import '../services/notification_inbox.dart';
import 'history_screen.dart';
import 'notifications_screen.dart';
import 'challenge_screen.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/skeleton.dart';
import '../utils/workout_session_summary.dart';
import '../utils/workout_plan.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.inbox, this.onStartWorkout});

  final NotificationInbox? inbox;
  final VoidCallback? onStartWorkout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _userData;

  // Keep one subscription so rebuilds never re-subscribe and flash a loading state.
  late final Stream<List<Map<String, dynamic>>> _sessions =
      AppDatabase.currentUser == null
      ? Stream.value(const <Map<String, dynamic>>[])
      : AppDatabase.watchSessions(AppDatabase.currentUser!.id);
  bool _isLoading = true;

  final List<Color> avatarColors = [
    const Color(0xFFFF6B6B),
    const Color(0xFF4ECDC4),
    const Color(0xFFFFE66D),
    const Color(0xFF95E1D3),
    const Color(0xFFF38181),
    const Color(0xFFAA96DA),
    const Color(0xFFFCBF49),
    const Color(0xFF06FFA5),
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final user = AppDatabase.currentUser;
      if (user != null) {
        final data = await AppDatabase.loadProfile(user.id);
        if (!mounted) return;

        if (data != null) {
          setState(() {
            _userData = data;
            _isLoading = false;
          });
        } else {
          await AppDatabase.ensureProfile(user);
          final defaultData = await AppDatabase.loadProfile(user.id);

          if (!mounted) return;
          setState(() {
            _userData = defaultData ?? {'name': 'User', 'totalPushUps': 0};
            _isLoading = false;
          });
        }
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load your profile: $error')),
      );
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Good Morning';
    } else if (hour < 17) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  String _getInitials(String name) {
    if (name.isEmpty || name.trim().isEmpty) return 'U';

    List<String> names = name
        .trim()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .toList();

    if (names.isEmpty) return 'U';

    if (names.length == 1) {
      String firstName = names[0];
      if (firstName.length >= 2) {
        return firstName.substring(0, 2).toUpperCase();
      } else if (firstName.isNotEmpty) {
        return '${firstName[0]}U'.toUpperCase();
      } else {
        return 'U';
      }
    } else {
      return '${names[0][0]}${names[1][0]}'.toUpperCase();
    }
  }

  Color _getAvatarColor(String name) {
    if (name.isEmpty) return avatarColors[0];
    int index = name.codeUnitAt(0) % avatarColors.length;
    return avatarColors[index];
  }

  Widget _buildDailyGoalProgress(
    BuildContext context, {
    required int completed,
    required int goal,
    required bool loading,
  }) {
    final safeGoal = goal > 0 ? goal : 1;
    final progress = (completed / safeGoal).clamp(0.0, 1.0);
    final remaining = (goal - completed).clamp(0, goal);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daily push-up goal',
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                loading ? '…' : '$completed / $goal',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: loading ? null : progress,
              minHeight: 10,
              backgroundColor: AppColors.inputBackground(context),
              valueColor: const AlwaysStoppedAnimation(AppColors.green),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loading
                ? 'Loading today’s progress…'
                : remaining == 0
                ? 'Daily goal completed. Great work!'
                : '$remaining more push-ups to reach your goal',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsistencySummary(
    BuildContext context,
    List<WorkoutSessionSummary> sessions,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    final activeDays = sessions
        .map((session) => session.timestamp)
        .whereType<DateTime>()
        .map(DateUtils.dateOnly)
        .where((day) => !day.isAfter(today))
        .toSet();
    var cursor = activeDays.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final daysThisWeek = activeDays
        .where((day) => !day.isBefore(weekStart))
        .length;
    final todaySessions = sessions.where((session) => session.isOnDay(today));
    final todayTotals = WorkoutTotals.of(todaySessions);
    final todaySessionsCount = todayTotals.sessionCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.inputBackground(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: _homeMetric(
              context,
              Icons.local_fire_department_rounded,
              '$streak day${streak == 1 ? '' : 's'}',
              'Current streak',
              Colors.orange,
            ),
          ),
          Container(width: 1, height: 36, color: AppColors.cardBorder(context)),
          Expanded(
            child: _homeMetric(
              context,
              Icons.calendar_month_rounded,
              '$daysThisWeek day${daysThisWeek == 1 ? '' : 's'}',
              'This week',
              AppColors.blue,
            ),
          ),
          Container(width: 1, height: 36, color: AppColors.cardBorder(context)),
          Expanded(
            child: _homeMetric(
              context,
              Icons.fitness_center_rounded,
              '$todaySessionsCount',
              'Sessions today',
              AppColors.green,
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeMetric(
    BuildContext context,
    IconData icon,
    String value,
    String label,
    Color color,
  ) => Column(
    children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(height: 4),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppColors.primaryText(context),
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.tertiaryText(context), fontSize: 9),
      ),
    ],
  );

  Widget _buildStartWorkoutButton(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: widget.onStartWorkout,
      icon: const Icon(Icons.play_arrow_rounded),
      label: const Text('Start Workout'),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 17),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
  );

  Widget _buildTodayPlan(
    BuildContext context,
    WorkoutPlan plan,
    bool isTrainingDay,
  ) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.cardBackground(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.cardBorder(context)),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: (isTrainingDay ? AppColors.green : AppColors.blue)
                .withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            isTrainingDay
                ? Icons.fitness_center_rounded
                : Icons.self_improvement_rounded,
            color: isTrainingDay ? AppColors.green : AppColors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTrainingDay
                    ? 'Today’s workout plan'
                    : 'Today is a recovery day',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${plan.goal.label} · ${plan.level.label} · ${plan.time.clock}',
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = AppDatabase.currentUser;
    final userName =
        (_userData?['name'] ?? user?.userMetadata?['name'] ?? 'User')
            .toString()
            .trim();
    final userInitials = userName.isEmpty ? 'U' : _getInitials(userName);
    final avatarColor = _getAvatarColor(userName.isEmpty ? 'U' : userName);
    final workoutPlan = user == null ? null : AppDatabase.workoutPlanFor(user);
    final isTrainingDay = workoutPlan?.trainingDays.contains(
      DateTime.now().weekday - 1,
    );

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: RefreshIndicator.noSpinner(
          onRefresh: _loadUserData,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24.0),
            children: AppMotion.staggered([
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_getGreeting()} 👋',
                          style: TextStyle(
                            fontSize: 18,
                            color: AppColors.secondaryText(context),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          switchInCurve: AppMotion.enter,
                          switchOutCurve: AppMotion.exit,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [...previous, ?current],
                          ),
                          child: _isLoading
                              ? const SkeletonLoading(
                                  key: ValueKey('name-loading'),
                                  label: 'Loading profile',
                                  child: SkeletonBlock(width: 150, height: 28),
                                )
                              : Text(
                                  userName,
                                  key: ValueKey('name-$userName'),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'PushXBricolage',
                                    color: AppColors.primaryText(context),
                                    letterSpacing: -0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (_isLoading)
                    const SkeletonBlock(width: 66, height: 66, radius: 33)
                  else
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            avatarColor.withValues(alpha: 0.8),
                            avatarColor,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.background(context),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: avatarColor,
                          child: Text(
                            userInitials,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (widget.inbox case final inbox?) ...[
                    const SizedBox(width: 12),
                    NotificationBell(inbox: inbox),
                  ],
                ],
              ),

              const SizedBox(height: 32),

              // Summary Cards (3 Cards in Row - Compact)
              StreamBuilder<List<Map<String, dynamic>>>(
                stream: _sessions,
                builder: (context, snapshot) {
                  int todayPushUps = 0;
                  var todaySessions = const <WorkoutSessionSummary>[];
                  if (snapshot.hasData) {
                    final today = DateTime.now();
                    todaySessions = snapshot.data!
                        .map(WorkoutSessionSummary.fromMap)
                        .where((s) => s.isOnDay(today))
                        .toList();
                    todayPushUps = todaySessions.fold<int>(
                      0,
                      (sum, s) => sum + s.pushUps,
                    );
                  }

                  return Column(
                    children: [
                      Row(
                        children: [
                          // Card 1: Total Push-ups
                          Expanded(
                            child: _buildCompactSummaryCard(
                              context,
                              icon: Icons.trending_up_rounded,
                              value: _isLoading
                                  ? null
                                  : (_userData?['totalPushUps'] as num?) ?? 0,
                              label: 'Total',
                              gradient: [
                                const Color(0xFFCDDC39),
                                const Color(0xFF8BC34A),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Card 2: Push-up Today
                          Expanded(
                            child: _buildCompactSummaryCard(
                              context,
                              icon: Icons.today_rounded,
                              value:
                                  snapshot.connectionState ==
                                          ConnectionState.waiting &&
                                      !snapshot.hasData
                                  ? null
                                  : todayPushUps,
                              label: 'Today',
                              gradient: [
                                const Color(0xFF03A9F4),
                                const Color(0xFF0288D1),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Card 3: Daily Goal
                          Expanded(
                            child: _buildCompactSummaryCard(
                              context,
                              icon: Icons.track_changes_rounded,
                              value: _isLoading
                                  ? null
                                  : (_userData?['dailyGoal'] as num?) ?? 50,
                              label: 'Goal',
                              gradient: [
                                const Color(0xFFFF9800),
                                const Color(0xFFFF5722),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildDailyGoalProgress(
                        context,
                        completed: todayPushUps,
                        goal: (_userData?['dailyGoal'] as num?)?.toInt() ?? 50,
                        loading:
                            _isLoading ||
                            (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                !snapshot.hasData),
                      ),
                      if (snapshot.hasData) ...[
                        const SizedBox(height: 12),
                        _buildConsistencySummary(
                          context,
                          snapshot.data!
                              .map(WorkoutSessionSummary.fromMap)
                              .toList(),
                        ),
                      ],
                      AnimatedSize(
                        duration: AppMotion.medium,
                        curve: AppMotion.standard,
                        alignment: Alignment.topCenter,
                        child: _buildTodayByExercise(todaySessions),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              _buildStartWorkoutButton(context),

              const SizedBox(height: 12),
              if (workoutPlan != null)
                _buildTodayPlan(context, workoutPlan, isTrainingDay ?? false),

              const SizedBox(height: 24),

              // Challenge Card
              PressableScale(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ChallengeScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF29451B), Color(0xFF426D24)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: 0.22),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.emoji_events_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '🏆 Join Challenge',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Compete & climb the leaderboard!',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Section Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Activity',
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const HistoryScreen(),
                        ),
                      );
                    },
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Recent activity from Supabase
              StreamBuilder<List<Map<String, dynamic>>>(
                stream: _sessions,
                builder: (context, snapshot) {
                  return AnimatedSwitcher(
                    duration: AppMotion.medium,
                    switchInCurve: AppMotion.enter,
                    switchOutCurve: AppMotion.exit,
                    transitionBuilder: AppMotion.fadeThrough,
                    layoutBuilder: AppMotion.topLayout,
                    child: _buildRecentActivity(snapshot),
                  );
                },
              ),

              const SizedBox(height: 20),
            ]),
          ),
        ),
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  /// Today's results per exercise, each with its own unit, so plank seconds
  /// are never added to repetitions.
  Widget _buildTodayByExercise(List<WorkoutSessionSummary> sessions) {
    if (sessions.isEmpty) return const SizedBox(width: double.infinity);
    final chips = <Widget>[];
    for (final kind in WorkoutKind.values) {
      final ofKind = sessions.where((s) => s.kind == kind);
      if (ofKind.isEmpty) continue;
      final totals = WorkoutTotals.of(ofKind);
      final value = kind.isHold
          ? '${formatSeconds(totals.holdSeconds)} hold'
          : '${totals.reps} reps';
      chips.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: kind.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kind.color.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(kind.icon, size: 16, color: kind.color),
              const SizedBox(width: 6),
              Text(
                '${kind.label} · $value',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Today by exercise',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(spacing: 8, runSpacing: 8, children: chips),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(
    AsyncSnapshot<List<Map<String, dynamic>>> snapshot,
  ) {
    if (snapshot.hasError) {
      return Container(
        key: const ValueKey('recent-error'),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder(context), width: 1),
        ),
        child: Text(
          'Could not load recent activity. Pull down to refresh.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.secondaryText(context)),
        ),
      );
    }

    if (!snapshot.hasData &&
        snapshot.connectionState == ConnectionState.waiting) {
      return const SkeletonLoading(
        key: ValueKey('recent-loading'),
        label: 'Loading recent activity',
        child: SkeletonRows(count: 3),
      );
    }

    final sessions = (snapshot.data ?? [])
        .take(3)
        .map(WorkoutSessionSummary.fromMap)
        .toList();

    if (sessions.isEmpty) {
      return Container(
        key: const ValueKey('recent-empty'),
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder(context), width: 1),
        ),
        child: Column(
          children: [
            Icon(
              Icons.fitness_center_rounded,
              size: 48,
              color: AppColors.secondaryText(context),
            ),
            const SizedBox(height: 16),
            Text(
              'No activity yet',
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start your first workout session!',
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey('recent-list'),
      children: [
        for (var i = 0; i < sessions.length; i++)
          FadeSlideIn(
            delay: AppMotion.staggerDelay(i),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: i < sessions.length - 1 ? 12 : 0,
              ),
              child: _buildPremiumHistoryItem(
                context,
                date: sessions[i].timestamp == null
                    ? '–'
                    : '${sessions[i].timestamp!.day}',
                month: sessions[i].timestamp == null
                    ? ''
                    : _getMonthName(sessions[i].timestamp!.month),
                status: sessions[i].label,
                value: sessions[i].resultText,
                duration: sessions[i].durationText,
                statusColor: sessions[i].color,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompactSummaryCard(
    BuildContext context, {
    required IconData icon,
    required num? value,
    required String label,
    required List<Color> gradient,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: value == null
                ? Semantics(
                    label: 'Loading $label',
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: SkeletonBlock(width: 40, height: 20),
                    ),
                  )
                : AnimatedCount(
                    value: value,
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'PushXBricolage',
                      letterSpacing: -0.5,
                    ),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumHistoryItem(
    BuildContext context, {
    required String date,
    required String month,
    required String status,
    required String value,
    required String duration,
    required Color statusColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.inputBackground(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.cardBorder(context),
                width: 1,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    date,
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    month,
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Text(
              duration,
              style: TextStyle(
                color: statusColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
