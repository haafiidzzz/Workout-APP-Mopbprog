import 'package:flutter/material.dart';

import '../services/pose/exercise_tracker.dart';
import '../utils/app_colors.dart';
import '../utils/exercise_demo_icon.dart';
import '../utils/motion.dart';

enum WorkoutFocus {
  fullBody('Full Body'),
  upperBody('Upper Body'),
  core('Core'),
  legs('Legs'),
  cardio('Cardio');

  const WorkoutFocus(this.label);
  final String label;
}

enum WorkoutType {
  pushUp('Push-Up', WorkoutFocus.upperBody, Exercise.pushUp),
  kneePushUp('Knee Push-Up', WorkoutFocus.upperBody, Exercise.kneePushUp),
  pullUp('Pull-Up', WorkoutFocus.upperBody, Exercise.pullUp),
  sitUp('Sit Up', WorkoutFocus.core, Exercise.sitUp),
  squat('Squat', WorkoutFocus.legs, Exercise.squat),
  plank('Plank', WorkoutFocus.core, Exercise.plank),
  jumpingJack('Jumping Jack', WorkoutFocus.cardio, Exercise.jumpingJack),
  gluteBridge('Glute Bridge', WorkoutFocus.legs, Exercise.gluteBridge),
  splitSquat('Split Squat', WorkoutFocus.legs, Exercise.splitSquat),
  standingKneeRaise(
    'Standing Knee Raise',
    WorkoutFocus.cardio,
    Exercise.standingKneeRaise,
  );

  const WorkoutType(this.title, this.focus, this.exercise);
  final String title;
  final WorkoutFocus focus;
  final Exercise exercise;
}

enum WorkoutProgram {
  fullBody(
    'Full Body Burn',
    WorkoutFocus.fullBody,
    'photo-1760084081757-6f918c08403b.jpg',
    'Combine upper-body, leg and core exercises using your body weight.',
    [
      WorkoutType.pushUp,
      WorkoutType.squat,
      WorkoutType.sitUp,
      WorkoutType.plank,
      WorkoutType.splitSquat,
      WorkoutType.standingKneeRaise,
    ],
  ),
  core(
    'Core Strength',
    WorkoutFocus.core,
    'photo-1757478558171-e8266d1c9d70.jpg',
    'Practice sit-ups and finish with a steady plank hold.',
    [WorkoutType.sitUp, WorkoutType.plank],
  ),
  upperBody(
    'Upper Body Power',
    WorkoutFocus.upperBody,
    'photo-1758599878868-52cced2f8154.jpg',
    'Build upper-body strength with standard and knee push-ups.',
    [WorkoutType.pushUp, WorkoutType.kneePushUp],
  );

  const WorkoutProgram(
    this.title,
    this.focus,
    this.photo,
    this.description,
    this.movements,
  );
  final String title;
  final WorkoutFocus focus;
  final String photo;
  final String description;
  final List<WorkoutType> movements;

  String get image => 'assets/exapp/media/$photo';
  String get equipment => 'No equipment';
}

enum _Scope { programs, movements }

enum _ProgramLength {
  any('Any length'),
  short('1–2 movements'),
  longer('3+ movements');

  const _ProgramLength(this.label);
  final String label;

  bool matches(WorkoutProgram program) => switch (this) {
    any => true,
    short => program.movements.length <= 2,
    longer => program.movements.length > 2,
  };
}

final _wordSeparators = RegExp(r'[^a-z0-9]+');
String _normalize(String input) =>
    input.toLowerCase().replaceAll(_wordSeparators, '');

class WorkoutCatalog extends StatefulWidget {
  const WorkoutCatalog({
    super.key,
    required this.onChooseProgram,
    required this.onChooseMovement,
    required this.isVisible,
    this.backButton,
  });

  final ValueChanged<WorkoutProgram> onChooseProgram;
  final ValueChanged<WorkoutType> onChooseMovement;
  final bool isVisible;
  final Widget? backButton;

  @override
  State<WorkoutCatalog> createState() => _WorkoutCatalogState();
}

class _WorkoutCatalogState extends State<WorkoutCatalog>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  late final _preview = AnimationController(
    vsync: this,
    duration: exerciseDemoDuration,
  );
  _Scope _scope = _Scope.programs;
  _ProgramLength _length = _ProgramLength.any;
  WorkoutFocus? _focus;
  bool _detailsOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updatePreviews();
  }

  @override
  void didUpdateWidget(covariant WorkoutCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) _updatePreviews();
  }

  @override
  void dispose() {
    _preview.dispose();
    _search.dispose();
    super.dispose();
  }

  void _open(VoidCallback action) {
    _preview.stop();
    FocusScope.of(context).unfocus();
    action();
  }

  void _updatePreviews() {
    final play =
        widget.isVisible &&
        !_detailsOpen &&
        _scope == _Scope.movements &&
        TickerMode.valuesOf(context).enabled &&
        !AppMotion.reduced(context);
    if (play) {
      if (!_preview.isAnimating) _preview.repeat();
    } else {
      _preview.stop();
    }
  }

  Future<void> _showMovementDetails(WorkoutType movement) async {
    if (_detailsOpen) return;
    _detailsOpen = true;
    _preview.stop();
    FocusScope.of(context).unfocus();
    final action = await showModalBottomSheet<Object>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.cardBackground(context),
      constraints: const BoxConstraints(maxWidth: 520),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _MovementDetailSheet(movement: movement),
    );
    if (!mounted) return;
    _detailsOpen = false;
    switch (action) {
      case WorkoutType movement:
        widget.onChooseMovement(movement);
      case WorkoutProgram program:
        widget.onChooseProgram(program);
      default:
        _updatePreviews();
    }
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _length = _ProgramLength.any;
      _focus = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final showingPrograms = _scope == _Scope.programs;
    final query = _normalize(_search.text);
    bool matches(String value) => _normalize(value).contains(query);
    final programs = WorkoutProgram.values
        .where(
          (program) =>
              _length.matches(program) &&
              (matches(program.title) ||
                  matches(program.focus.label) ||
                  matches(program.equipment) ||
                  program.movements.any((movement) => matches(movement.title))),
        )
        .toList();
    final movements = WorkoutType.values
        .where(
          (movement) =>
              (_focus == null || _focus == movement.focus) &&
              (matches(movement.title) || matches(movement.focus.label)),
        )
        .toList();
    final foreground = AppColors.primaryText(context);
    final background = AppColors.cardBackground(context);
    final secondary = AppColors.secondaryText(context);

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Row(
                  children: [
                    if (widget.backButton case final button?) ...[
                      button,
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose Your Workout',
                            style: TextStyle(
                              color: foreground,
                              fontSize: 29,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${WorkoutProgram.values.length} programs · ${WorkoutType.values.length} movements',
                            style: TextStyle(color: secondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: showingPrograms
                        ? 'Search programs or movements'
                        : 'Search movements',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close_rounded),
                          ),
                    filled: true,
                    fillColor: background,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        for (final (scope, label) in [
                          (_Scope.programs, 'Programs'),
                          (_Scope.movements, 'Movements'),
                        ])
                          Expanded(
                            child: Semantics(
                              selected: _scope == scope,
                              child: TextButton(
                                onPressed: () {
                                  FocusScope.of(context).unfocus();
                                  setState(() => _scope = scope);
                                  _updatePreviews();
                                },
                                style: TextButton.styleFrom(
                                  backgroundColor: _scope == scope
                                      ? AppColors.green
                                      : background,
                                  foregroundColor: _scope == scope
                                      ? Colors.black
                                      : secondary,
                                  minimumSize: const Size(44, 44),
                                ),
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (showingPrograms) ...[
                  Row(
                    children: [
                      Icon(Icons.tune_rounded, size: 16, color: secondary),
                      const SizedBox(width: 6),
                      Text(
                        'FILTERS',
                        style: TextStyle(
                          color: secondary,
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _chipRow([
                    for (final length in _ProgramLength.values)
                      _chip(
                        length.label,
                        _length == length,
                        () => setState(() => _length = length),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${programs.length} ${programs.length == 1 ? 'program' : 'programs'}',
                          style: TextStyle(
                            color: foreground,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (_length != _ProgramLength.any)
                        TextButton(
                          onPressed: _resetFilters,
                          child: const Text('Clear filters'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (programs.isEmpty)
                    _noMatches('No programs match your search.')
                  else
                    _catalogGrid([
                      for (final program in programs)
                        _programCard(context, program),
                    ]),
                ] else ...[
                  _chipRow([
                    _chip(
                      'All movements',
                      _focus == null,
                      () => setState(() => _focus = null),
                    ),
                    for (final focus in WorkoutFocus.values.where(
                      (f) => f != WorkoutFocus.fullBody,
                    ))
                      _chip(
                        focus.label,
                        _focus == focus,
                        () => setState(() => _focus = focus),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  if (movements.isEmpty)
                    _noMatches('No movements match your search.')
                  else
                    _catalogGrid([
                      for (final movement in movements)
                        _movementCard(context, movement),
                    ]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _noMatches(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(
      message,
      style: TextStyle(color: AppColors.secondaryText(context)),
    ),
  );

  Widget _chipRow(List<Widget> children) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(spacing: 8, children: children),
  );

  Widget _chip(String label, bool selected, VoidCallback onSelect) =>
      ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelect(),
        showCheckmark: false,
        shape: const StadiumBorder(),
        backgroundColor: AppColors.cardBackground(context),
        selectedColor: AppColors.green,
        side: BorderSide(
          color: selected ? Colors.transparent : AppColors.cardBorder(context),
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.black : AppColors.primaryText(context),
          fontSize: 12,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        ),
        visualDensity: VisualDensity.compact,
      );

  Widget _catalogGrid(List<Widget> cards) => LayoutBuilder(
    builder: (context, constraints) => Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final card in cards)
          SizedBox(width: (constraints.maxWidth - 12) / 2, child: card),
      ],
    ),
  );

  Widget _programCard(BuildContext context, WorkoutProgram program) =>
      _CatalogCard(
        onTap: () => _open(() => widget.onChooseProgram(program)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1.5,
              child: Ink.image(
                image: AssetImage(program.image),
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.focus.label.toUpperCase(),
                    style: TextStyle(
                      color: AppColors.isDark(context)
                          ? AppColors.green
                          : const Color(0xFF507A26),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    program.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${program.movements.length} movements',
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

  Widget _movementCard(BuildContext context, WorkoutType movement) =>
      _CatalogCard(
        onTap: () => _showMovementDetails(movement),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.4,
                child: Ink(
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ExerciseDemoIcon(
                        exercise: movement.exercise,
                        size: 88,
                        animation: AppMotion.reduced(context)
                            ? const AlwaysStoppedAnimation(.25)
                            : _preview,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(5, 7, 5, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movement.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      movement.focus.label,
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
        ),
      );
}

class _MovementDetailSheet extends StatelessWidget {
  const _MovementDetailSheet({required this.movement});

  final WorkoutType movement;

  List<String> get _tips => switch (movement) {
    WorkoutType.pushUp => const [
      'Start with your hands below your shoulders.',
      'Lower your chest while keeping your body in a straight line.',
      'Push back up until your arms are straight.',
    ],
    WorkoutType.kneePushUp => const [
      'Start with your hands under your shoulders and knees on the floor.',
      'Lower your chest while keeping shoulders, hips, and knees in line.',
      'Push back up with control until your arms are straight.',
    ],
    WorkoutType.pullUp => const [
      'Use a secure pull-up bar and start from a comfortable hang.',
      'Pull as high as you can comfortably and keep the movement controlled.',
      'Lower back to your hanging position to count one rep.',
    ],
    WorkoutType.sitUp => const [
      'Lie on your back with your knees bent and feet planted.',
      'Raise your torso toward your knees.',
      'Lower your torso with control to complete the rep.',
    ],
    WorkoutType.squat => const [
      'Start standing tall with your feet about shoulder-width apart.',
      'Bend your hips and knees while keeping your chest up.',
      'Return to standing before starting the next rep.',
    ],
    WorkoutType.plank => const [
      'Place your forearms on the floor with elbows below your shoulders.',
      'Keep your shoulders, hips, and feet in line.',
      'Hold the position and breathe steadily.',
    ],
    WorkoutType.jumpingJack => const [
      'Start with your feet together and your arms down.',
      'Open your feet as you lift both hands overhead.',
      'Return to feet together and lower both arms.',
    ],
    WorkoutType.gluteBridge => const [
      'Lie on your back with your knees bent and feet flat.',
      'Keep your shoulders down and lift your hips into line with your knees.',
      'Lower your hips with control.',
    ],
    WorkoutType.splitSquat => const [
      'Stand with one foot forward and that leg closest to the camera.',
      'Bend both knees to lower your hips while keeping your chest up.',
      'Stand tall again without moving your feet.',
    ],
    WorkoutType.standingKneeRaise => const [
      'Stand tall with the working leg closest to the camera.',
      'Bend and lift that knee toward hip height without leaning back.',
      'Lower your foot to the floor before the next rep.',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final foreground = AppColors.primaryText(context);
    final secondary = AppColors.secondaryText(context);
    final programs = WorkoutProgram.values
        .where((program) => program.movements.contains(movement))
        .toList();
    final tips = _tips;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 204,
              decoration: BoxDecoration(
                color: AppColors.isDark(context)
                    ? AppPalette.dark.background
                    : AppPalette.dark.cardBackground,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                children: [
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: LoopingExerciseDemo(
                        exercise: movement.exercise,
                        size: 176,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: AppPalette.dark.inputBackground,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Text(
                          movement.focus.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                movement.title,
                style: TextStyle(
                  color: foreground,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'PushXBricolage',
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final (index, tip) in tips.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 10,
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.black,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(tip, style: TextStyle(color: secondary)),
                    ),
                  ],
                ),
              ),
            if (programs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'IN ${programs.length} ${programs.length == 1 ? 'PROGRAM' : 'PROGRAMS'}',
                style: TextStyle(
                  color: secondary,
                  fontSize: 11,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final program in programs)
                    ActionChip(
                      avatar: CircleAvatar(
                        backgroundImage: AssetImage(program.image),
                      ),
                      label: Text(
                        program.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      shape: const StadiumBorder(),
                      backgroundColor: AppColors.inputBackground(context),
                      side: BorderSide.none,
                      onPressed: () => Navigator.of(context).pop(program),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppColors.green,
                foregroundColor: Colors.black,
              ),
              onPressed: () => Navigator.of(context).pop(movement),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Open workout guide'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: child),
  );
}

class WorkoutProgramView extends StatelessWidget {
  const WorkoutProgramView({
    super.key,
    required this.program,
    required this.backButton,
    required this.onChooseMovement,
  });

  final WorkoutProgram program;
  final Widget backButton;
  final ValueChanged<WorkoutType> onChooseMovement;

  @override
  Widget build(BuildContext context) {
    final background = AppColors.background(context);
    final secondary = AppColors.secondaryText(context);
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              children: [
                Stack(
                  alignment: Alignment.bottomLeft,
                  children: [
                    Positioned.fill(
                      child: Image.asset(program.image, fit: BoxFit.cover),
                    ),
                    Container(
                      constraints: const BoxConstraints(minHeight: 240),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, background],
                          stops: const [.28, 1],
                        ),
                      ),
                    ),
                    Positioned(top: 16, left: 20, child: backButton),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 100, 20, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            program.focus.label.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w800,
                              color: AppColors.isDark(context)
                                  ? AppColors.green
                                  : const Color(0xFF507A26),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            program.title,
                            style: const TextStyle(
                              fontSize: 31,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'PushXBricolage',
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        program.description,
                        style: TextStyle(color: secondary, height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _programStat(
                              Icons.fitness_center_rounded,
                              '${program.movements.length} movements',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _programStat(
                              Icons.inventory_2_outlined,
                              program.equipment,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Movements',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final movement in program.movements)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _CatalogCard(
                            onTap: () => onChooseMovement(movement),
                            child: ListTile(
                              leading: ExerciseDemoIcon(
                                exercise: movement.exercise,
                                size: 46,
                              ),
                              title: Text(
                                movement.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(movement.focus.label),
                              trailing: const Icon(Icons.chevron_right_rounded),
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
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => onChooseMovement(program.movements.first),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Open first movement'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _programStat(IconData icon, String label) => Builder(
    builder: (context) => DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 17,
              color: AppColors.isDark(context)
                  ? AppColors.green
                  : const Color(0xFF507A26),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    ),
  );
}
