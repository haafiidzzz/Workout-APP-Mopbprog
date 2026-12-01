import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/workout_session_summary.dart';

typedef _DailyMetric = ({
  String label,
  int value,
  int best,
  Color color,
  String Function(int) format,
});

enum _Period {
  week('Week'),
  month('Month'),
  year('Year');

  const _Period(this.label);
  final String label;
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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

class ProgressActivity extends StatefulWidget {
  const ProgressActivity({super.key, required this.sessions});

  final List<WorkoutSessionSummary> sessions;

  @override
  State<ProgressActivity> createState() => _ProgressActivityState();
}

class _ProgressActivityState extends State<ProgressActivity> {
  _Period period = _Period.week;
  int? selection;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final sessions = widget.sessions.where(
      (s) => s.timestamp != null && !s.timestamp!.isAfter(now),
    );
    final byDate = <DateTime, List<WorkoutSessionSummary>>{};
    for (final session in sessions) {
      (byDate[DateUtils.dateOnly(session.timestamp!)] ??= []).add(session);
    }
    final daily = byDate.map(
      (day, workouts) => MapEntry(day, WorkoutTotals.of(workouts)),
    );
    final start = switch (period) {
      _Period.week => DateTime(now.year, now.month, now.day - now.weekday + 1),
      _Period.month => DateTime(now.year, now.month),
      _Period.year => DateTime(now.year),
    };
    final labels = switch (period) {
      _Period.week => _days,
      _Period.month => [
        for (
          int i = 0;
          i * 7 < DateUtils.getDaysInMonth(now.year, now.month);
          i++
        )
          'W${i + 1}',
      ],
      _Period.year => _months,
    };
    final repsByBucket = List.filled(labels.length, 0);
    for (final entry in daily.entries.where((e) => !e.key.isBefore(start))) {
      final index = switch (period) {
        _Period.week => entry.key.weekday - 1,
        _Period.month => (entry.key.day - 1) ~/ 7,
        _Period.year => entry.key.month - 1,
      };
      repsByBucket[index] += entry.value.reps;
    }
    final totals = WorkoutTotals.of(
      sessions.where((s) => !s.timestamp!.isBefore(start)),
    );
    final day = daily[today] ?? WorkoutTotals.of(const []);
    int best(int Function(WorkoutTotals) metric) =>
        daily.values.fold(0, (n, d) => math.max(n, metric(d)));
    final average = totals.sessionCount == 0
        ? 0
        : (totals.durationSeconds / totals.sessionCount).round();
    final metrics = <_DailyMetric>[
      (
        label: 'Workout time',
        value: day.durationSeconds,
        best: best((d) => d.durationSeconds),
        color: AppColors.green,
        format: formatSeconds,
      ),
      (
        label: 'Repetitions',
        value: day.reps,
        best: best((d) => d.reps),
        color: AppColors.orange,
        format: (int n) => '$n',
      ),
      (
        label: 'Plank hold',
        value: day.holdSeconds,
        best: best((d) => d.holdSeconds),
        color: AppColors.blue,
        format: formatSeconds,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, today),
        const SizedBox(height: 16),
        _dailyRings(metrics),
        const SizedBox(height: 12),
        _chart(context, labels, repsByBucket, totals.reps),
        const SizedBox(height: 12),
        _statRow(
          _stat(
            context,
            Icons.fitness_center_rounded,
            'Workouts completed',
            '${totals.sessionCount}',
          ),
          _stat(context, Icons.repeat_rounded, 'Repetitions', '${totals.reps}'),
        ),
        const SizedBox(height: 10),
        _statRow(
          _stat(
            context,
            Icons.timer_outlined,
            'Plank hold',
            formatSeconds(totals.holdSeconds),
          ),
          _stat(
            context,
            Icons.schedule_rounded,
            'Average session',
            formatSeconds(average),
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, DateTime today) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    runSpacing: 10,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progress',
            style: TextStyle(
              fontSize: 30,
              height: 1.15,
              fontWeight: FontWeight.w900,
              color: AppColors.primaryText(context),
            ),
          ),
          Text(
            '${_days[today.weekday - 1]}, ${today.day} ${_months[today.month - 1]}',
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
        ],
      ),
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Wrap(
          children: [
            for (final p in _Period.values)
              Semantics(
                selected: p == period,
                child: TextButton(
                  onPressed: () => setState(() {
                    period = p;
                    selection = null;
                  }),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 38),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: p == period
                        ? AppColors.green
                        : Colors.transparent,
                    foregroundColor: p == period
                        ? Colors.black
                        : AppColors.secondaryText(context),
                  ),
                  child: Text(
                    p.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _dailyRings(List<_DailyMetric> metrics) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppPalette.dark.cardBackground,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppPalette.dark.cardBorder),
    ),
    child: Row(
      children: [
        Flexible(
          flex: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 142),
            child: LayoutBuilder(
              builder: (context, box) {
                final size = box.maxWidth;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    for (int i = 0; i < metrics.length; i++)
                      SizedBox.square(
                        dimension: size * (0.92 - i * .23),
                        child: CircularProgressIndicator(
                          value: metrics[i].best == 0
                              ? 0
                              : metrics[i].value / metrics[i].best,
                          strokeWidth: size * .075,
                          strokeCap: StrokeCap.round,
                          color: metrics[i].color,
                          backgroundColor: metrics[i].color.withValues(
                            alpha: .18,
                          ),
                        ),
                      ),
                    const Icon(Icons.bolt_rounded, color: Colors.white),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Today / daily best',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              for (final m in metrics)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.circle, size: 8, color: m.color),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              m.label,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: m.format(m.value),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                            TextSpan(
                              text: ' / ${m.format(m.best)}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _statRow(Widget first, Widget second) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: first),
      const SizedBox(width: 10),
      Expanded(child: second),
    ],
  );

  Widget _stat(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) => Container(
    padding: const EdgeInsets.all(16),
    decoration: _surface(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: AppColors.orange.withValues(alpha: .14),
          child: Icon(
            icon,
            size: 17,
            color: AppColors.isDark(context)
                ? AppColors.orange
                : Colors.deepOrange.shade800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryText(context),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondaryText(context),
          ),
        ),
      ],
    ),
  );

  BoxDecoration _surface(BuildContext context) => BoxDecoration(
    color: AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: AppColors.cardBorder(context)),
  );

  Widget _chart(
    BuildContext context,
    List<String> labels,
    List<int> repsByBucket,
    int totalReps,
  ) {
    final selected = selection;
    final peak = math.max(1, repsByBucket.reduce(math.max));
    String repsLabel(int count) => '$count ${count == 1 ? 'rep' : 'reps'}';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _surface(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selected == null
                ? 'Total reps this ${period.label.toLowerCase()}'
                : 'Reps · ${labels[selected]}',
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
          Text(
            repsLabel(selected == null ? totalReps : repsByBucket[selected]),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < repsByBucket.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == i,
                    label: '${labels[i]}, ${repsLabel(repsByBucket[i])}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () =>
                          setState(() => selection = selected == i ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 100,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  height: 5 + 95 * repsByBucket[i] / peak,
                                  decoration: BoxDecoration(
                                    color: selected == i
                                        ? AppColors.green
                                        : repsByBucket[i] == 0
                                        ? AppColors.inputBackground(context)
                                        : AppColors.primaryText(context),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                labels[i],
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondaryText(context),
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
          ),
        ],
      ),
    );
  }
}
