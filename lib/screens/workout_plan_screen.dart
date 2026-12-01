import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/workout_plan.dart';
import 'workout_catalog.dart';

class WorkoutPlanScreen extends StatefulWidget {
  const WorkoutPlanScreen({
    super.key,
    required this.onSave,
    this.initial,
    this.inProfile = false,
  });

  final Future<void> Function(WorkoutPlan) onSave;
  final WorkoutPlan? initial;
  final bool inProfile;

  @override
  State<WorkoutPlanScreen> createState() => _WorkoutPlanScreenState();
}

class _WorkoutPlanScreenState extends State<WorkoutPlanScreen> {
  late WorkoutPlan _plan = widget.initial ?? const WorkoutPlan();
  late int _step = widget.inProfile && widget.initial != null ? 3 : 0;
  late bool _editing = _step != 3;
  bool _saving = false;
  String? _error;

  void _back() {
    if (_saving) return;
    if (_step > 0 && _editing) {
      setState(() {
        _step--;
        _error = null;
      });
    } else if (widget.inProfile) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_plan);
      if (mounted && widget.inProfile) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save your plan. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.isDark(context)
        ? AppColors.green
        : const Color(0xFF507A26);
    final secondary = AppColors.secondaryText(context);
    final review = _step == 3;
    final title = switch (_step) {
      0 => 'What is your main goal?',
      1 => 'What is your fitness level?',
      2 => 'Set your workout schedule',
      _ => 'Your weekly plan',
    };
    final description = switch (_step) {
      0 => 'Choose what you want to focus on.',
      1 => 'Choose the level that fits how you train today.',
      2 => 'Choose how often and when you prefer to train.',
      _ => null,
    };
    return PopScope(
      canPop: !_saving && (!_editing || _step == 0),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _editing && _step > 0) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background(context),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                    child: Row(
                      children: [
                        if (widget.inProfile || _step > 0) ...[
                          IconButton.filledTonal(
                            onPressed: _saving ? null : _back,
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.cardBackground(
                                context,
                              ),
                              foregroundColor: AppColors.primaryText(context),
                              fixedSize: const Size.square(44),
                            ),
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          const SizedBox(width: 12),
                        ],
                        if (!review) ...[
                          Expanded(
                            child: Row(
                              spacing: 6,
                              children: [
                                for (var i = 0; i < 3; i++)
                                  Expanded(
                                    child: Container(
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: i <= _step
                                            ? AppColors.green
                                            : AppColors.cardBorder(context),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${_step + 1}/3',
                            style: TextStyle(color: secondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (review) ...[
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Chip(
                                avatar: Icon(
                                  Icons.check,
                                  size: 16,
                                  color: Colors.black,
                                ),
                                label: Text(
                                  'PLAN READY',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                backgroundColor: AppColors.green,
                                side: BorderSide.none,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 32,
                              height: 1.06,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (description != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              description,
                              style: TextStyle(color: secondary),
                            ),
                          ],
                          const SizedBox(height: 22),
                          ...switch (_step) {
                            0 => [_goals()],
                            1 => _levels(),
                            2 => _schedule(),
                            _ => _review(accent),
                          },
                        ],
                      ),
                    ),
                  ),
                  if (_error case final message?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        message,
                        style: const TextStyle(color: AppColors.red),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: AppColors.primaryText(context),
                          foregroundColor: AppColors.background(context),
                        ),
                        onPressed: _saving
                            ? null
                            : !review
                            ? () => setState(() => _step++)
                            : _editing
                            ? _save
                            : () => setState(() {
                                _editing = true;
                                _step = 0;
                              }),
                        child: Text(
                          _saving
                              ? 'Saving…'
                              : _step < 2
                              ? 'Continue'
                              : _step == 2
                              ? 'Build my plan'
                              : !_editing
                              ? 'Edit plan'
                              : widget.inProfile
                              ? 'Save changes'
                              : 'Get started',
                          style: const TextStyle(fontWeight: FontWeight.w800),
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
    );
  }

  Widget _goals() {
    const icons = [
      Icons.local_fire_department_outlined,
      Icons.fitness_center_rounded,
      Icons.eco_outlined,
      Icons.monitor_heart_outlined,
    ];
    return _twoColumns([
      for (final goal in TrainingGoal.values)
        _option(
          selected: _plan.goal == goal,
          filled: true,
          onTap: () => setState(() => _plan = _plan.copyWith(goal: goal)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 122),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _badge(icons[goal.index], _plan.goal == goal),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      goal.description,
                      style: TextStyle(
                        fontSize: 12,
                        color: _plan.goal == goal
                            ? Colors.white70
                            : AppColors.secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ]);
  }

  List<Widget> _levels() => [
    for (final level in TrainingLevel.values)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _option(
          selected: _plan.level == level,
          onTap: () => setState(() => _plan = _plan.copyWith(level: level)),
          child: Row(
            children: [
              Row(
                spacing: 3,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 7,
                      height: 11.0 + i * 8,
                      decoration: BoxDecoration(
                        color: i <= level.index
                            ? AppColors.green
                            : AppColors.cardBorder(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(child: _optionText(level.label, level.description)),
              const SizedBox(width: 8),
              Icon(
                _plan.level == level
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                size: 23,
                color: _plan.level == level
                    ? AppColors.green
                    : AppColors.secondaryText(context),
              ),
            ],
          ),
        ),
      ),
  ];

  List<Widget> _schedule() {
    const icons = [
      Icons.wb_twilight,
      Icons.wb_sunny_outlined,
      Icons.wb_cloudy_outlined,
      Icons.nightlight_outlined,
    ];
    return [
      _caption('DAYS PER WEEK'),
      const SizedBox(height: 8),
      Row(
        spacing: 6,
        children: [
          for (var day = 2; day <= 6; day++)
            Expanded(
              child: _option(
                padding: const EdgeInsets.symmetric(vertical: 14),
                selected: _plan.days == day,
                filled: true,
                onTap: () => setState(() => _plan = _plan.copyWith(days: day)),
                child: Center(
                  child: Text(
                    '$day',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 22),
      _caption('PREFERRED TIME'),
      const SizedBox(height: 8),
      _twoColumns([
        for (final time in TrainingTime.values)
          _option(
            selected: _plan.time == time,
            onTap: () => setState(() => _plan = _plan.copyWith(time: time)),
            child: Row(
              children: [
                _badge(icons[time.index], _plan.time == time),
                const SizedBox(width: 8),
                Expanded(child: _optionText(time.label, time.clock)),
              ],
            ),
          ),
      ]),
    ];
  }

  List<Widget> _review(Color accent) {
    final days = _plan.trainingDays;
    final routines = switch (_plan.goal) {
      TrainingGoal.manageWeight => [
        WorkoutProgram.fullBody,
        WorkoutProgram.core,
        WorkoutProgram.fullBody,
      ],
      TrainingGoal.strength => [
        _plan.level == TrainingLevel.beginner
            ? WorkoutProgram.fullBody
            : WorkoutProgram.upperBody,
        WorkoutProgram.core,
        WorkoutProgram.fullBody,
      ],
      TrainingGoal.mobility => [WorkoutProgram.core, WorkoutProgram.fullBody],
      TrainingGoal.active => [
        WorkoutProgram.fullBody,
        WorkoutProgram.core,
        if (_plan.level == TrainingLevel.advanced) WorkoutProgram.upperBody,
      ],
    };
    final trainingByDay = {
      for (final (index, day) in days.indexed)
        day: routines[index % routines.length],
    };
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          for (final (value, label) in [
            ('${days.length}', 'Sessions'),
            ('${7 - days.length}', 'Rest days'),
            (_plan.time.clock, 'Preferred time'),
          ])
            Expanded(
              child: Material(
                color: AppColors.cardBackground(context),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          color: accent,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      _caption('${_plan.goal.label} · ${_plan.level.label}'),
      const SizedBox(height: 8),
      for (final (index, day) in weekdays.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: trainingByDay[index] == null
                ? AppColors.inputBackground(context)
                : AppColors.cardBackground(context),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  SizedBox(width: 40, child: _caption(day)),
                  if (trainingByDay[index] case final program?) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        program.image,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _optionText(
                        program.title,
                        '${program.movements.length} movements',
                      ),
                    ),
                  ] else ...[
                    const Icon(Icons.nightlight_outlined, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Active rest')),
                  ],
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _caption(String text) => Text(
    text,
    style: TextStyle(
      color: AppColors.secondaryText(context),
      fontSize: 12,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _optionText(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      Text(
        subtitle,
        style: TextStyle(color: AppColors.secondaryText(context), fontSize: 12),
      ),
    ],
  );

  Widget _badge(IconData icon, bool selected) => CircleAvatar(
    radius: 19,
    backgroundColor: selected
        ? AppColors.green
        : AppColors.inputBackground(context),
    foregroundColor: selected ? Colors.black : AppColors.primaryText(context),
    child: Icon(icon, size: 19),
  );

  Widget _twoColumns(List<Widget> children) => LayoutBuilder(
    builder: (context, box) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final child in children)
          SizedBox(
            width: box.maxWidth < 265 ? box.maxWidth : (box.maxWidth - 10) / 2,
            child: child,
          ),
      ],
    ),
  );

  Widget _option({
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
    bool filled = false,
    EdgeInsetsGeometry padding = const EdgeInsets.all(12),
  }) {
    final useSolid = selected && filled;
    return Semantics(
      selected: selected,
      child: Material(
        color: useSolid
            ? AppPalette.dark.cardBackground
            : AppColors.cardBackground(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: selected ? AppColors.green : AppColors.cardBorder(context),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _saving ? null : onTap,
          child: Padding(
            padding: padding,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: useSolid ? Colors.white : AppColors.primaryText(context),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
