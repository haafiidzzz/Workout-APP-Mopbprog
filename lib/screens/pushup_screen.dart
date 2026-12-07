import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/exercise_demo_icon.dart';
import '../utils/motion.dart';
import 'workout_catalog.dart';
import 'workout_session_screen.dart';

/// Returns [duration], or zero when the platform asks to reduce motion.
Duration _motionDuration(BuildContext context, Duration duration) =>
    AppMotion.reduced(context) ? Duration.zero : duration;

/// [AnimatedSwitcher] layout that keeps outgoing children visible while they
/// fade out but stops them from receiving taps, so a control that is leaving
/// cannot be pressed twice.
AnimatedSwitcherLayoutBuilder _inertSwitcherLayout({
  Alignment alignment = Alignment.center,
  StackFit fit = StackFit.loose,
}) {
  return (Widget? current, List<Widget> previous) => Stack(
    alignment: alignment,
    fit: fit,
    children: [
      for (final child in previous)
        IgnorePointer(
          key: child.key,
          child: TickerMode(enabled: false, child: child),
        ),
      if (current != null)
        IgnorePointer(key: current.key, ignoring: false, child: current),
    ],
  );
}

class PushupScreen extends StatefulWidget {
  const PushupScreen({super.key, this.initialWorkout});

  final WorkoutType? initialWorkout;

  @override
  State<PushupScreen> createState() => _PushupScreenState();
}

class _PushupScreenState extends State<PushupScreen> {
  WorkoutType? _selectedWorkout;
  WorkoutProgram? _selectedProgram;

  void _showMovement(WorkoutType type) =>
      setState(() => _selectedWorkout = type);

  void _goBack() {
    setState(() {
      if (_selectedWorkout != null) {
        _selectedWorkout = null;
      } else {
        _selectedProgram = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final workout = _selectedWorkout;
    final program = _selectedProgram;
    final showingCatalog = workout == null && program == null;
    return PopScope(
      canPop: showingCatalog,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !showingCatalog) _goBack();
      },
      child: IndexedStack(
        sizing: StackFit.expand,
        index: showingCatalog ? 0 : 1,
        children: [
          WorkoutCatalog(
            isVisible: showingCatalog,
            backButton: ModalRoute.canPopOf(context) == true
                ? _WorkoutBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  )
                : null,
            onChooseProgram: (program) =>
                setState(() => _selectedProgram = program),
            onChooseMovement: _showMovement,
          ),
          AnimatedSwitcher(
            duration: _motionDuration(context, AppMotion.medium),
            switchInCurve: AppMotion.enter,
            switchOutCurve: AppMotion.exit,
            transitionBuilder: AppMotion.fadeThrough,
            layoutBuilder: _inertSwitcherLayout(fit: StackFit.expand),
            child: KeyedSubtree(
              key: ValueKey<Object?>(workout ?? program),
              child: workout != null
                  ? _buildInstructions(context, workout, program)
                  : program != null
                  ? WorkoutProgramView(
                      program: program,
                      backButton: _WorkoutBackButton(onPressed: _goBack),
                      onChooseMovement: _showMovement,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructions(
    BuildContext context,
    WorkoutType workout,
    WorkoutProgram? program,
  ) {
    final movements = program?.movements ?? WorkoutType.values;
    final index = movements.indexOf(workout);
    final next = index + 1 < movements.length ? movements[index + 1] : null;
    return PushupInstructionScreen(
      workoutType: workout,
      movementIndex: index,
      movementCount: movements.length,
      nextWorkout: next,
      onNext: next == null ? null : () => _showMovement(next),
      onBack: _goBack,
      onStart: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => WorkoutSessionScreen(exercise: workout.exercise),
          ),
        );
      },
    );
  }
}

class _WorkoutBackButton extends StatelessWidget {
  const _WorkoutBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      scale: 0.9,
      child: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.cardBackground(context),
          foregroundColor: AppColors.primaryText(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.cardBorder(context)),
          ),
        ),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
      ),
    );
  }
}

// ==================== INSTRUCTION SCREEN ====================
class PushupInstructionScreen extends StatelessWidget {
  final WorkoutType workoutType;
  final int movementIndex;
  final int movementCount;
  final VoidCallback onBack;
  final VoidCallback onStart;
  final WorkoutType? nextWorkout;
  final VoidCallback? onNext;

  const PushupInstructionScreen({
    super.key,
    required this.workoutType,
    required this.movementIndex,
    required this.movementCount,
    required this.onBack,
    required this.onStart,
    this.nextWorkout,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final instructions = switch (workoutType) {
      WorkoutType.pushUp => const [
        (
          'Position your phone',
          'Place it 2-3 meters away in landscape mode, to your side.',
        ),
        (
          'Show your full body',
          'Keep shoulders, elbows, hips, knees, and feet in frame.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
        (
          'Keep your body straight',
          'Lower your chest, then push back up with control.',
        ),
      ],
      WorkoutType.kneePushUp => const [
        ('Position your phone', 'Place it to your side in landscape mode.'),
        (
          'Show your full body',
          'Keep shoulders, hands, hips, knees, and ankles in view.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
        (
          'Keep your knees down',
          'Lower your chest with shoulders, hips, and knees in line. Press back up with control.',
        ),
      ],
      WorkoutType.pullUp => const [
        (
          'Set up a pull-up bar',
          'Use a secure bar. Place your phone upright in portrait mode with the bar and your upper body in view.',
        ),
        (
          'Keep your arms in view',
          'Frame your shoulders, elbows, and hands from the hang to the top of the pull.',
        ),
        (
          'Pull as high as you can comfortably',
          'Start hanging, pull up with control, then lower back to your starting position to count a rep.',
        ),
      ],
      WorkoutType.sitUp => const [
        (
          'Position your phone',
          'Place it 2-3 meters away in landscape mode, to your side.',
        ),
        (
          'Show your full body',
          'Keep shoulders, hips, knees, and feet in frame.',
        ),
        (
          'Start lying down',
          'Keep your torso and knees visible throughout each sit-up.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
      WorkoutType.squat => const [
        (
          'Position your phone',
          'Keep the phone upright in portrait mode, 2-3 meters away.',
        ),
        (
          'Stand sideways',
          'Keep your head, hips, knees, and ankles in the camera frame.',
        ),
        (
          'Squat with control',
          'Bend your knees, then return to a fully standing position.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
      WorkoutType.plank => const [
        (
          'Position your phone',
          'Place it in landscape mode where your full body is visible.',
        ),
        (
          'Turn sideways',
          'Keep your shoulders, hips, knees, and ankles in frame.',
        ),
        (
          'Hold a straight plank',
          'Keep your body aligned; time counts while your form is detected.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
      WorkoutType.jumpingJack => const [
        (
          'Face the camera',
          'Keep the phone upright. Leave room to see both hands overhead and your feet when they move apart.',
        ),
        (
          'Open arms and feet together',
          'Start with arms down and feet together. Raise both arms and move your feet apart.',
        ),
        (
          'Return to the starting position',
          'Lower both arms and bring your feet together to finish the rep.',
        ),
      ],
      WorkoutType.gluteBridge => const [
        (
          'Place the phone to your side',
          'Use landscape mode with your shoulders, hips, knees, and ankles in view.',
        ),
        (
          'Start on your back',
          'Bend your knees and plant your feet on the floor.',
        ),
        (
          'Raise and lower your hips',
          'Keep your shoulders down and raise your hips into line with your shoulders and knees. Lower with control.',
        ),
      ],
      WorkoutType.splitSquat => const [
        (
          'Turn sideways',
          'Keep the phone upright so your shoulders, hips, and both feet are visible.',
        ),
        (
          'Set your stance',
          'Step one foot forward with that leg closest to the camera. Keep both feet in place.',
        ),
        (
          'Bend and stand tall',
          'Lower your hips by bending both knees. Keep your chest up as you return to the start.',
        ),
      ],
      WorkoutType.standingKneeRaise => const [
        (
          'Turn sideways',
          'Keep the phone upright. Leave a slight gap so both ankles stay visible.',
        ),
        (
          'Lift the nearer knee',
          'Bend the knee closest to the camera and lift it toward hip height. Keep your chest upright.',
        ),
        (
          'Return your foot to the floor',
          'Use the same leg for this set. Turn around for a set on the other leg.',
        ),
      ],
    };

    final foreground = AppColors.primaryText(context);
    final secondary = AppColors.secondaryText(context);
    final surface = AppColors.cardBackground(context);
    final portrait = workoutType.exercise.usesPortrait;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _WorkoutBackButton(onPressed: onBack),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Workout guide',
                          style: TextStyle(
                            color: secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Semantics(
                          label:
                              'Movement ${movementIndex + 1} of $movementCount',
                          excludeSemantics: true,
                          child: Text(
                            '${movementIndex + 1}/$movementCount',
                            style: TextStyle(
                              color: foreground,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    workoutType.title,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 34,
                      height: 1.10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _detailLabel(
                        context,
                        Icons.accessibility_new_rounded,
                        workoutType.focus.label,
                      ),
                      _detailLabel(
                        context,
                        portrait
                            ? Icons.stay_current_portrait
                            : Icons.stay_current_landscape,
                        portrait ? 'Portrait camera' : 'Landscape camera',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ExerciseDemoPlayer(
                    exercise: workoutType.exercise,
                    onNext: onNext,
                    nextMovementLabel: nextWorkout?.title,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Camera setup',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.cardBorder(context)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        spacing: 14,
                        children: [
                          for (final (index, instruction)
                              in instructions.indexed)
                            _buildInstruction(
                              context,
                              '${index + 1}',
                              instruction.$1,
                              instruction.$2,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.videocam_rounded, size: 21),
                  label: const Text(
                    'Start Camera',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 54),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailLabel(BuildContext context, IconData icon, String label) {
    final color = AppColors.secondaryText(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        border: Border.all(color: AppColors.cardBorder(context)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstruction(
    BuildContext context,
    String number,
    String title,
    String description,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: AppColors.green,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ==================== CAMERA SCREEN ====================
