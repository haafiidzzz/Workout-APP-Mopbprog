import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/workout_session_summary.dart';

const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

class ProgressActivity extends StatefulWidget {
  const ProgressActivity({super.key, required this.sessions});

  final List<WorkoutSessionSummary> sessions;

  @override
  State<ProgressActivity> createState() => _ProgressActivityState();
}

class _ProgressActivityState extends State<ProgressActivity> {
  late DateTime _month;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _month = DateTime(today.year, today.month);
    _selectedDay = today;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final sessionsByDay = <DateTime, List<WorkoutSessionSummary>>{};
    for (final session in widget.sessions) {
      final timestamp = session.timestamp;
      if (timestamp == null || timestamp.isAfter(DateTime.now())) continue;
      final date = DateUtils.dateOnly(timestamp);
      (sessionsByDay[date] ??= []).add(session);
    }
    final selectedSessions = sessionsByDay[_selectedDay] ?? const [];
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final offset = DateTime(_month.year, _month.month).weekday - 1;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Progress',
          style: TextStyle(
            fontSize: 30,
            height: 1.15,
            fontWeight: FontWeight.w900,
            fontFamily: 'PushXBricolage',
            color: AppColors.primaryText(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Kalender aktivitas workout',
          style: TextStyle(color: AppColors.secondaryText(context)),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _surface(context),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Bulan sebelumnya',
                    onPressed: () => setState(() {
                      _month = DateTime(_month.year, _month.month - 1);
                      _selectedDay = DateTime(_month.year, _month.month, 1);
                    }),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '${_months[_month.month - 1]} ${_month.year}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bulan berikutnya',
                    onPressed:
                        _month.year == today.year && _month.month == today.month
                        ? null
                        : () => setState(() {
                            _month = DateTime(_month.year, _month.month + 1);
                            _selectedDay = DateTime(
                              _month.year,
                              _month.month,
                              1,
                            );
                          }),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final day in _weekdays)
                    Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (var row = 0; row < cellCount ~/ 7; row++)
                Row(
                  children: [
                    for (var column = 0; column < 7; column++)
                      Expanded(
                        child: _dayCell(
                          context,
                          row * 7 + column - offset + 1,
                          daysInMonth,
                          today,
                          sessionsByDay,
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Ada workout',
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${sessionsByDay.entries.where((e) => e.key.year == _month.year && e.key.month == _month.month).length} hari latihan',
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _surface(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_selectedDay.day} ${_months[_selectedDay.month - 1]} ${_selectedDay.year}',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (selectedSessions.isEmpty)
                Text(
                  'Belum ada workout pada tanggal ini.',
                  style: TextStyle(color: AppColors.secondaryText(context)),
                )
              else ...[
                Text(
                  '${selectedSessions.length} sesi workout',
                  style: TextStyle(color: AppColors.secondaryText(context)),
                ),
                const SizedBox(height: 8),
                for (final session in selectedSessions)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(session.icon, size: 19, color: session.color),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            session.label,
                            style: TextStyle(
                              color: AppColors.primaryText(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          session.resultText,
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _dayCell(
    BuildContext context,
    int day,
    int daysInMonth,
    DateTime today,
    Map<DateTime, List<WorkoutSessionSummary>> sessionsByDay,
  ) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 44);
    final date = DateTime(_month.year, _month.month, day);
    final active = sessionsByDay.containsKey(date);
    final selected = DateUtils.isSameDay(date, _selectedDay);
    final isToday = DateUtils.isSameDay(date, today);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '$day ${_months[_month.month - 1]}${active ? ', ada workout' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selectedDay = date),
        child: SizedBox(
          height: 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.green : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  border: isToday && !selected
                      ? Border.all(color: AppColors.green)
                      : null,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: selected
                        ? Colors.black
                        : AppColors.primaryText(context),
                    fontWeight: selected || isToday
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: active ? AppColors.green : Colors.transparent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _surface(BuildContext context) => BoxDecoration(
    color: AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: AppColors.cardBorder(context)),
  );
}
