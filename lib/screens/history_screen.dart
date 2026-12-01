import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/app_database.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/skeleton.dart';
import '../utils/workout_session_summary.dart';

enum HistoryPeriod {
  week('7 Days'),
  month('30 Days'),
  allTime('All Time');

  const HistoryPeriod(this.label);
  final String label;
}
import '../utils/workout_session_utils.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.sessions});

  /// Optional session source (rows shaped like `AppDatabase.watchSessions`).
  /// Defaults to the signed-in user's Supabase stream.
  final Stream<List<Map<String, dynamic>>>? sessions;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryPeriod _period = HistoryPeriod.week;

  /// `null` shows every exercise.
  WorkoutKind? _filter;

  late Stream<List<Map<String, dynamic>>> _sessions = _watchSessions();

  // Created once (not in build) so changing filters never re-subscribes and
  // flashes a loading state.
  Stream<List<Map<String, dynamic>>> _watchSessions() {
    if (widget.sessions != null) return widget.sessions!;
    final user = AppDatabase.currentUser;
    return user == null
        ? Stream.value(const <Map<String, dynamic>>[])
        : AppDatabase.watchSessions(user.id);
  }

  void _retry() => setState(() => _sessions = _watchSessions());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _sessions,
          builder: (context, snapshot) {
            final Widget child;
            if (snapshot.hasError) {
              child = _buildError(snapshot.error);
            } else if (!snapshot.hasData &&
                snapshot.connectionState == ConnectionState.waiting) {
              child = _buildLoading();
            } else if (snapshot.data?.isNotEmpty != true) {
              child = _buildEmptyState(context);
            } else {
              child = _buildContent(
                snapshot.data!.map(WorkoutSessionSummary.fromMap).toList(),
              );
            }
            return AnimatedSwitcher(
              duration: AppMotion.medium,
              switchInCurve: AppMotion.enter,
              switchOutCurve: AppMotion.exit,
              transitionBuilder: AppMotion.fadeThrough,
              layoutBuilder: AppMotion.topLayout,
              child: child,
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // States
  // ---------------------------------------------------------------------------

  Widget _buildLoading() {
    return ListView(
      key: const ValueKey('loading'),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
      children: [
        _buildHeader(),
        const SizedBox(height: 28),
        const SkeletonLoading(
          label: 'Loading your workouts',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(height: 46, radius: 16),
              SizedBox(height: 14),
              SkeletonBlock(width: 216, height: 32, radius: 16),
              SizedBox(height: 24),
              SkeletonStats(count: 2),
              SizedBox(height: 24),
              SkeletonCard(child: SkeletonChart(height: 160)),
              SizedBox(height: 24),
              SkeletonRows(count: 2),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError(Object? error) {
    return Column(
      key: const ValueKey('error'),
      children: [
        Padding(padding: const EdgeInsets.all(24), child: _buildHeader()),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FadeSlideIn(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 64,
                      color: AppColors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Could not load workout history',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Check your connection and try again.\n$error',
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 24),
                    PressableScale(
                      child: ElevatedButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Again'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Center(
      key: const ValueKey('empty'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: AppMotion.staggered([
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.cardBackground(context),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.history_rounded,
              size: 80,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'No History Yet',
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start your first workout to see history',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 32),
          if (canPop)
            PressableScale(
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Start Workout',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _buildContent(List<WorkoutSessionSummary> allSessions) {
    final sessions = _applyFilters(allSessions);
    final totals = WorkoutTotals.of(sessions);
    final selectionKey = ValueKey('${_period.name}|${_filter?.name}');

    return SingleChildScrollView(
      key: const ValueKey('content'),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: AppMotion.staggered([
          _buildHeader(),
          const SizedBox(height: 28),
          _buildPeriodSelector(),
          const SizedBox(height: 14),
          _buildExerciseFilter(),
          const SizedBox(height: 24),
          _buildStatisticsCards(totals),
          const SizedBox(height: 24),
          _buildChartSection(sessions),
          const SizedBox(height: 24),
          _buildRecommendations(sessions, totals),
          const SizedBox(height: 32),
          _buildSessionsHeader(sessions.length),
          const SizedBox(height: 16),
          // Re-staggers the list whenever the period or exercise changes.
          AnimatedSwitcher(
            duration: AppMotion.medium,
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            layoutBuilder: AppMotion.topLayout,
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: KeyedSubtree(
              key: selectionKey,
              child: _buildSessionsList(sessions),
            ),
          ),
        ]),
      ),
    );
  }

  List<WorkoutSessionSummary> _applyFilters(
    List<WorkoutSessionSummary> sessions,
  ) {
    final cutoff = switch (_period) {
      HistoryPeriod.week => DateTime.now().subtract(const Duration(days: 7)),
      HistoryPeriod.month => DateTime.now().subtract(const Duration(days: 30)),
      HistoryPeriod.allTime => null,
    };
    return sessions.where((s) {
      if (_filter != null && s.kind != _filter) return false;
      if (cutoff == null) return true;
      final t = s.timestamp;
      return t != null && t.isAfter(cutoff);
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Header & filters
  // ---------------------------------------------------------------------------

  Widget _buildHeader() {
    final canPop = Navigator.of(context).canPop();
    return Row(
      children: [
        if (canPop) ...[
          PressableScale(
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.cardBorder(context),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.primaryText(context),
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Workout History',
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSelector() {
    const periods = HistoryPeriod.values;
    final index = periods.indexOf(_period);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Stack(
        children: [
          // Sliding highlight behind the selected period.
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(-1 + 2 * index / (periods.length - 1), 0),
              duration: AppMotion.medium,
              curve: AppMotion.standard,
              child: FractionallySizedBox(
                widthFactor: 1 / periods.length,
                heightFactor: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.green.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final period in periods)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _period = period),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: AnimatedDefaultTextStyle(
                        duration: AppMotion.medium,
                        curve: AppMotion.standard,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: period == _period
                              ? Colors.white
                              : AppColors.secondaryText(context),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        child: Text(period.label),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseFilter() {
    final options = <WorkoutKind?>[null, ...WorkoutKind.values];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final kind = options[i];
          final selected = kind == _filter;
          final color = kind?.color ?? AppColors.green;
          return PressableScale(
            child: GestureDetector(
              onTap: () => setState(() => _filter = kind),
              child: AnimatedContainer(
                duration: AppMotion.medium,
                curve: AppMotion.standard,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected
                      ? color.withValues(alpha: 0.18)
                      : AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? color : AppColors.cardBorder(context),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      kind?.icon ?? Icons.grid_view_rounded,
                      size: 16,
                      color: selected
                          ? color
                          : AppColors.secondaryText(context),
                    ),
                    const SizedBox(width: 6),
                    AnimatedDefaultTextStyle(
                      duration: AppMotion.medium,
                      style: TextStyle(
                        color: selected
                            ? AppColors.primaryText(context)
                            : AppColors.secondaryText(context),
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                      child: Text(kind?.label ?? 'All'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Statistics
  // ---------------------------------------------------------------------------

  Widget _buildStatisticsCards(WorkoutTotals totals) {
    final filter = _filter;
    final List<Widget> cards;
    if (filter == WorkoutKind.plank) {
      cards = [
        _buildStatCard(
          icon: Icons.timer_rounded,
          value: totals.holdSeconds,
          format: formatSeconds,
          label: 'Total Hold',
          color: AppColors.lightGreen,
        ),
        _buildStatCard(
          icon: Icons.emoji_events_rounded,
          value: totals.bestHoldSeconds,
          format: formatSeconds,
          label: 'Best Hold',
          color: AppColors.orange,
        ),
      ];
    } else if (filter != null) {
      cards = [
        _buildStatCard(
          icon: Icons.fitness_center_rounded,
          value: totals.reps,
          format: (v) => '$v',
          label: 'Total Reps',
          color: AppColors.green,
        ),
        _buildStatCard(
          icon: Icons.trending_up_rounded,
          value: totals.averageReps,
          format: (v) => '$v',
          label: 'Reps / Session',
          color: AppColors.lightGreen,
        ),
      ];
    } else {
      cards = [
        _buildStatCard(
          icon: Icons.fitness_center_rounded,
          value: totals.reps,
          format: (v) => '$v',
          label: 'Total Reps',
          color: AppColors.green,
        ),
        _buildStatCard(
          icon: Icons.self_improvement_rounded,
          value: totals.holdSeconds,
          format: formatSeconds,
          label: 'Plank Hold',
          color: AppColors.lightGreen,
        ),
      ];
    }
    cards.add(
      _buildStatCard(
        icon: Icons.schedule_rounded,
        value: totals.durationSeconds,
        format: formatSeconds,
        label: 'Session Time',
        color: AppColors.blue,
      ),
    );

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required int value,
    required String Function(int) format,
    required String label,
    required Color color,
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
          AnimatedContainer(
            duration: AppMotion.medium,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: Icon(icon, key: ValueKey(icon), color: color, size: 20),
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedCount(
              value: value,
              format: format,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            child: Text(
              label,
              key: ValueKey(label),
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Chart
  // ---------------------------------------------------------------------------

  Widget _buildChartSection(List<WorkoutSessionSummary> sessions) {
    final showHold = _filter == WorkoutKind.plank;
    final chartData = _prepareChartData(sessions, showHold: showHold);
    final unit = showHold ? 'sec hold' : 'reps';
    final bucket = _period == HistoryPeriod.allTime ? 'month' : 'day';
    final title = showHold ? 'Plank hold per $bucket' : 'Reps per $bucket';
    final accent = _filter?.color ?? AppColors.green;
    final peak = chartData.fold<double>(0, (m, e) => e.y > m ? e.y : m);
    // A multiple of 4 keeps the four grid steps on whole numbers.
    final maxY = peak == 0 ? 8.0 : ((peak * 1.2) / 4).ceil() * 4.0;
    final barWidth = switch (chartData.length) {
      > 20 => 6.0,
      > 8 => 12.0,
      _ => 20.0,
    };

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedContainer(
                duration: AppMotion.medium,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.bar_chart_rounded, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.medium,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    title,
                    key: ValueKey(title),
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.standard,
            alignment: Alignment.topLeft,
            child: _filter == null
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Plank hold time is tracked separately and not added to reps.',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 200,
            // Bars grow in when the period changes; switching exercises
            // morphs the existing bars through fl_chart's swap animation.
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_period),
              tween: Tween(begin: 0, end: 1),
              duration: AppMotion.reduced(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 700),
              curve: AppMotion.enter,
              builder: (context, grow, _) => BarChart(
                swapAnimationDuration: AppMotion.slow,
                swapAnimationCurve: AppMotion.standard,
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final value = chartData[group.x].y.toInt();
                        return BarTooltipItem(
                          showHold
                              ? '${formatSeconds(value)} hold'
                              : '$value $unit',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= chartData.length) {
                            return const SizedBox.shrink();
                          }
                          final everyNth = chartData.length > 20 ? 5 : 1;
                          final isLast = i == chartData.length - 1;
                          if (i % everyNth != 0 && !isLast) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              chartData[i].label,
                              style: TextStyle(
                                color: AppColors.secondaryText(context),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      axisNameWidget: Text(
                        showHold ? 'seconds' : 'reps',
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 10,
                        ),
                      ),
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        interval: maxY / 4,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: TextStyle(
                              color: AppColors.secondaryText(context),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 4,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: AppColors.cardBorder(context),
                        strokeWidth: 1,
                      );
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    for (var i = 0; i < chartData.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: chartData[i].y * grow,
                            gradient: LinearGradient(
                              colors: [accent.withValues(alpha: 0.7), accent],
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            ),
                            width: barWidth,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(barWidth / 3),
                              topRight: Radius.circular(barWidth / 3),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Daily buckets for 7/30 days, monthly buckets (last 6 months) otherwise.
  /// Plank seconds are charted only when the plank filter is active, so rep
  /// totals never include hold time.
  List<ChartData> _prepareChartData(
    List<WorkoutSessionSummary> sessions, {
    required bool showHold,
  }) {
    final relevant = sessions.where((s) => s.isHold == showHold);
    final now = DateTime.now();
    final chartData = <ChartData>[];

    if (_period == HistoryPeriod.allTime) {
      for (var i = 5; i >= 0; i--) {
        final month = DateTime(now.year, now.month - i);
        final total = relevant
            .where((s) {
              final t = s.timestamp;
              return t != null &&
                  t.year == month.year &&
                  t.month == month.month;
            })
            .fold<int>(0, (sum, s) => sum + s.primaryValue);
        chartData.add(
          ChartData(label: _getMonthName(month.month), y: total.toDouble()),
        );
      }
      return chartData;
    }

    final days = _period == HistoryPeriod.week ? 7 : 30;
    for (var i = days - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month, now.day - i);
      final label = days == 7
          ? (i == 0 ? 'Today' : _getDayLabel(date))
          : '${date.day}';
      final total = relevant
          .where((s) => s.isOnDay(date))
          .fold<int>(0, (sum, s) => sum + s.primaryValue);
      chartData.add(ChartData(label: label, y: total.toDouble()));
    }
    return chartData;
  }

  String _getDayLabel(DateTime date) {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return days[date.weekday % 7];
  }

  // ---------------------------------------------------------------------------
  // Recommendations
  // ---------------------------------------------------------------------------

  Widget _buildRecommendations(
    List<WorkoutSessionSummary> sessions,
    WorkoutTotals totals,
  ) {
    final recommendations = _generateRecommendations(sessions, totals);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.green.withValues(alpha: 0.1),
            AppColors.green.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.green.withValues(alpha: 0.3),
          width: 1,
        ),
        border: Border.all(
          color: AppColors.green.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.2),
                  color: AppColors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.lightbulb_rounded,
                  color: AppColors.green,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Recommendations',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.standard,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              layoutBuilder: AppMotion.topLayout,
              child: Column(
                key: ValueKey(recommendations.join('|')),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < recommendations.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i < recommendations.length - 1 ? 12 : 0,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 7),
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              recommendations[i],
                              style: TextStyle(
                                color: AppColors.primaryText(context),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _generateRecommendations(
    List<WorkoutSessionSummary> sessions,
    WorkoutTotals totals,
  ) {
    if (sessions.isEmpty) {
      return [
        'Start your fitness journey today!',
        'Start with a comfortable number of reps and focus on good form',
        'Consistency is key - try to workout daily',
      ];
    }

    final recommendations = <String>[];

    if (totals.repSessionCount > 0) {
      final avgReps = totals.averageReps;
      if (avgReps < 20) {
        recommendations.add(
          'Great start! Try to build up your reps per session',
        );
        recommendations.add('Focus on proper form over quantity');
      } else if (avgReps < 50) {
        recommendations.add('You\'re doing well! Aim for 50 reps next');
        recommendations.add('Consider doing 3 sets with short breaks');
      } else if (avgReps < 100) {
        recommendations.add(
          'Excellent progress! Challenge yourself to hit 100',
        );
      } else {
        recommendations.add('Amazing! You\'re building great strength! 🏆');
        recommendations.add('Maintain your routine and inspire others');
      }
    }

    if (totals.holdSessionCount > 0) {
      final best = totals.bestHoldSeconds;
      if (best < 30) {
        recommendations.add('Build up to a steady 30-second plank');
      } else if (best < 60) {
        recommendations.add('Aim for a 60-second plank with hips level');
      } else {
        recommendations.add('Strong core! Add 10 seconds to your next plank');
      }
    }

    if (sessions.length < 3) {
      recommendations.add('Try to workout at least 3 times this week');
    } else if (sessions.length >= 5) {
      recommendations.add('Great consistency! Keep up the daily routine');
    }

    return recommendations;
  }

  // ---------------------------------------------------------------------------
  // Session list
  // ---------------------------------------------------------------------------

  Widget _buildSessionsHeader(int count) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.blue.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.list_rounded,
            color: AppColors.blue,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'All Sessions',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 8),
        AnimatedCount(
          value: count,
          format: (v) => '$v ${v == 1 ? 'session' : 'sessions'}',
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSessionsList(List<WorkoutSessionSummary> sessions) {
    if (sessions.isEmpty) {
      final what = _filter == null ? 'workouts' : '${_filter!.label} sessions';
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Column(
          children: [
            Icon(
              _filter?.icon ?? Icons.event_busy_rounded,
              size: 36,
              color: AppColors.secondaryText(context),
            ),
            const SizedBox(height: 12),
            Text(
              'No $what in this period',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < sessions.length; i++)
          i <= AppMotion.maxStaggerIndex
              ? FadeSlideIn(
                  delay: AppMotion.staggerDelay(i),
                  child: _buildSessionTile(sessions[i]),
                )
              : _buildSessionTile(sessions[i]),
      ],
    );
  }

  Widget _buildSessionTile(WorkoutSessionSummary session) {
    final timestamp = session.timestamp;
    final color = session.color;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  timestamp == null ? '–' : '${timestamp.day}',
                  style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timestamp == null ? '' : _getMonthName(timestamp.month),
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(session.icon, size: 16, color: color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        session.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primaryText(context),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: AppColors.secondaryText(context),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${session.durationText} session',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(maxWidth: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              session.resultText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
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
}

class ChartData {
  final String label;
  final double y;

  ChartData({required this.label, required this.y});
}
