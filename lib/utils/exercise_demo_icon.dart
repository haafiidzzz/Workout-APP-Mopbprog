import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/pose/exercise_tracker.dart';
import 'app_colors.dart';
import 'motion.dart';
import 'workout_viewfinder.dart';

const exerciseDemoDuration = Duration(seconds: 6);

/// Exercise pose shared by the workout catalog and movement player.
class ExerciseDemoIcon extends StatelessWidget {
  const ExerciseDemoIcon({
    super.key,
    required this.exercise,
    required this.size,
    this.animation = const AlwaysStoppedAnimation(0.25),
    this.color,
  });

  final Exercise exercise;
  final double size;
  final Animation<double> animation;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _DemoPainter(
          exercise,
          animation,
          color ??
              (AppColors.isDark(context)
                  ? AppColors.green
                  : const Color(0xFF507A26)),
        ),
      ),
    );
  }
}

/// Auto-playing demonstration for a movement detail.
class LoopingExerciseDemo extends StatefulWidget {
  const LoopingExerciseDemo({
    super.key,
    required this.exercise,
    required this.size,
    this.color,
  });

  final Exercise exercise;
  final double size;
  final Color? color;

  @override
  State<LoopingExerciseDemo> createState() => _LoopingExerciseDemoState();
}

class _LoopingExerciseDemoState extends State<LoopingExerciseDemo>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: exerciseDemoDuration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !AppMotion.reduced(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExerciseDemoIcon(
    exercise: widget.exercise,
    size: widget.size,
    color: widget.color,
    animation: AppMotion.reduced(context)
        ? const AlwaysStoppedAnimation(.25)
        : _controller,
  );
}

class ExerciseDemoPlayer extends StatefulWidget {
  const ExerciseDemoPlayer({
    super.key,
    required this.exercise,
    this.nextMovementLabel,
    this.onNext,
  });

  final Exercise exercise;
  final String? nextMovementLabel;
  final VoidCallback? onNext;

  @override
  State<ExerciseDemoPlayer> createState() => _ExerciseDemoPlayerState();
}

class _ExerciseDemoPlayerState extends State<ExerciseDemoPlayer>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: exerciseDemoDuration,
  );
  bool _paused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updatePlayback();
  }

  void _updatePlayback() {
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_paused && !AppMotion.reduced(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final dark = AppColors.isDark(context);
    final foreground = AppColors.primaryText(context);
    final secondary = AppColors.secondaryText(context);
    final surface = AppColors.cardBackground(context);
    final field = dark ? const Color(0xFF151B12) : const Color(0xFFEAF0E3);
    final ink = dark ? AppColors.green : const Color(0xFF416C24);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
              child: Text(
                'Movement demo',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: field,
                borderRadius: BorderRadius.circular(16),
              ),
              child: WorkoutViewfinder(
                color: ink.withValues(alpha: .55),
                child: SizedBox(
                  height: 184,
                  child: Center(
                    child: ExerciseDemoIcon(
                      exercise: widget.exercise,
                      size: 172,
                      color: ink,
                      animation: reduced
                          ? const AlwaysStoppedAnimation(.25)
                          : _controller,
                    ),
                  ),
                ),
              ),
            ),
            if (!reduced) ...[
              const SizedBox(height: 10),
              ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => LinearProgressIndicator(
                    value: _controller.value,
                    color: ink,
                    backgroundColor: AppColors.cardBorder(context),
                    borderRadius: BorderRadius.circular(4),
                    minHeight: 3,
                  ),
                ),
              ),
            ],
            if (!reduced || widget.onNext != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!reduced)
                    IconButton.filled(
                      tooltip: _paused ? 'Play demo' : 'Pause demo',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.black,
                        fixedSize: const Size.square(44),
                      ),
                      onPressed: () {
                        setState(() => _paused = !_paused);
                        _updatePlayback();
                      },
                      icon: Icon(
                        _paused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                      ),
                    ),
                  const SizedBox(width: 8),
                  if (widget.onNext case final next?)
                    Expanded(
                      child: Tooltip(
                        message: 'Next movement',
                        child: TextButton(
                          onPressed: next,
                          style: TextButton.styleFrom(
                            foregroundColor: foreground,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Up next',
                                      style: TextStyle(
                                        color: secondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      widget.nextMovementLabel ??
                                          'Next movement',
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.skip_next_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DemoPainter extends CustomPainter {
  _DemoPainter(this.exercise, this.animation, this.ink)
    : super(repaint: animation);

  final Exercise exercise;
  final Animation<double> animation;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    // Two complete demonstrations, with a gentle reversal at each endpoint.
    final phase = (1 - math.cos(animation.value * 4 * math.pi)) / 2;
    final scale = size.shortestSide / 100;
    canvas.save();
    canvas.translate(
      (size.width - 100 * scale) / 2,
      (size.height - 100 * scale) / 2,
    );
    canvas.scale(scale);

    final bones = Paint()
      ..color = ink
      ..strokeWidth = 4.8
      ..strokeCap = StrokeCap.round;
    final support = Paint()
      ..color = ink.withValues(alpha: 0.42)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    late Offset head, shoulder, elbow, wrist, hip, knee, ankle, foot;
    switch (exercise) {
      case Exercise.pushUp:
      case Exercise.plank:
        final plank = exercise.isHold;
        // The toes stay planted while the straight body pivots around them.
        // During a plank only a small breathing motion is visible.
        foot = const Offset(88, 77);
        final angle = plank ? 0.26 + 0.018 * phase : 0.48 - 0.35 * phase;
        final axis = Offset(-math.cos(angle), -math.sin(angle));
        ankle = foot + const Offset(-1, -5);
        knee = ankle + axis * 17;
        hip = knee + axis * 18;
        shoulder = hip + axis * 25;
        head = shoulder + axis * 11;
        if (plank) {
          elbow = const Offset(29, 76);
          wrist = const Offset(13, 76);
        } else {
          wrist = const Offset(32, 76);
          elbow = _bentElbow(shoulder, wrist, 17, 1);
        }
        canvas.drawLine(const Offset(9, 79), const Offset(93, 79), support);
      case Exercise.pullUp:
        canvas.drawLine(const Offset(29, 20), const Offset(74, 20), support);
        wrist = const Offset(56, 20);
        shoulder = Offset(55 - 9 * phase, 51 - 26 * phase);
        elbow = _bentElbow(shoulder, wrist, 16, -1);
        head = shoulder + const Offset(-4, -10);
        hip = shoulder + const Offset(1, 19);
        knee = hip + const Offset(1, 13);
        ankle = knee + const Offset(-7, 10);
        foot = ankle + const Offset(6, 1);
      case Exercise.sitUp:
        hip = const Offset(52, 73);
        knee = const Offset(68, 53);
        ankle = const Offset(79, 73);
        foot = const Offset(88, 74);
        final angle = 0.14 + 1.4 * phase;
        final spine = Offset(-math.cos(angle), -math.sin(angle));
        final front = Offset(math.sin(angle), -math.cos(angle));
        shoulder = hip + spine * 27;
        head = shoulder + spine * 11;
        elbow = shoulder - spine * 9 + front * 10;
        wrist = shoulder + front * 5;
        canvas.drawLine(const Offset(8, 77), const Offset(93, 77), support);
      case Exercise.squat:
        ankle = const Offset(49, 86);
        foot = const Offset(60, 87);
        final shinAngle = 0.04 + 0.48 * phase;
        final thighAngle = 0.06 + 1.49 * phase;
        final trunkAngle = 0.04 + 0.42 * phase;
        knee = ankle + Offset.fromDirection(shinAngle - math.pi / 2, 22);
        hip = knee + Offset.fromDirection(-math.pi / 2 - thighAngle, 22);
        shoulder = hip + Offset.fromDirection(trunkAngle - math.pi / 2, 24);
        head = shoulder + Offset.fromDirection(trunkAngle - math.pi / 2, 9);
        elbow = shoulder + Offset.fromDirection(1.3 - 1.0 * phase, 13);
        wrist = elbow + Offset.fromDirection(1.1 - 1.7 * phase, 12);
        canvas.drawLine(const Offset(25, 89), const Offset(76, 89), support);
      case Exercise.jumpingJack:
        final hop = math.sin(phase * math.pi) * 5;
        head = Offset(50, 19 - hop);
        shoulder = Offset(55, 31 - hop);
        hip = Offset(53, 55 - hop);
        final armAngle = math.pi / 2 - 2.95 * phase;
        final legAngle = math.pi / 2 - .56 * phase;
        elbow = shoulder + Offset.fromDirection(armAngle, 13);
        wrist = elbow + Offset.fromDirection(armAngle, 13);
        knee = hip + Offset.fromDirection(legAngle, 15);
        ankle = Offset(
          knee.dx + Offset.fromDirection(legAngle, 14).dx,
          84 - hop,
        );
        foot = ankle + const Offset(3, 2);
        Offset mirrored(Offset p) => Offset(100 - p.dx, p.dy);
        for (final (from, to) in [
          (head, shoulder),
          (shoulder, elbow),
          (elbow, wrist),
          (shoulder, hip),
          (hip, knee),
          (knee, ankle),
          (ankle, foot),
        ]) {
          canvas.drawLine(mirrored(from), mirrored(to), bones);
        }
        canvas.drawLine(shoulder, mirrored(shoulder), bones);
        canvas.drawLine(hip, mirrored(hip), bones);
        canvas.drawLine(const Offset(15, 89), const Offset(85, 89), support);
      case Exercise.gluteBridge:
        head = const Offset(12, 69);
        shoulder = const Offset(23, 72);
        hip = Offset(45, 73 - 16 * phase);
        knee = const Offset(67, 44);
        ankle = const Offset(77, 71);
        foot = const Offset(88, 74);
        elbow = const Offset(35, 73);
        wrist = const Offset(45, 74);
        canvas.drawLine(const Offset(7, 78), const Offset(93, 78), support);
      case Exercise.bicepsCurl:
        head = const Offset(44, 17);
        shoulder = const Offset(45, 29);
        elbow = const Offset(45, 47);
        wrist = elbow + Offset.fromDirection(math.pi / 2 - 2.72 * phase, 17);
        hip = const Offset(45, 54);
        knee = const Offset(45, 69);
        ankle = const Offset(45, 85);
        foot = const Offset(55, 87);
        canvas.drawLine(const Offset(25, 89), const Offset(75, 89), support);
      case Exercise.kneePushUp:
        knee = const Offset(73, 75);
        final tilt = .56 - .37 * phase;
        final body = Offset(-math.cos(tilt), -math.sin(tilt));
        hip = knee + body * 23;
        shoulder = hip + body * 22;
        head = shoulder + body * 10;
        ankle = knee + const Offset(12, -15);
        foot = ankle + const Offset(6, 2);
        wrist = const Offset(33, 75);
        elbow = _bentElbow(shoulder, wrist, 17, 1);
        canvas.drawLine(const Offset(13, 79), const Offset(92, 79), support);
      case Exercise.splitSquat:
        ankle = const Offset(69, 85);
        foot = const Offset(79, 87);
        knee =
            ankle + Offset.fromDirection(-math.pi / 2 + .12 + .4 * phase, 23);
        hip = knee + Offset.fromDirection(-math.pi / 2 - .43 - .99 * phase, 25);
        shoulder = hip + const Offset(2, -23);
        head = shoulder + const Offset(2, -10);
        elbow = shoulder + const Offset(3, 13);
        wrist = elbow + const Offset(8, 5);
        final backKnee = Offset(43 - 4 * phase, 64 + 13 * phase);
        const backAnkle = Offset(28, 82);
        canvas.drawLine(hip, backKnee, support);
        canvas.drawLine(backKnee, backAnkle, support);
        canvas.drawLine(backAnkle, const Offset(23, 87), support);
        canvas.drawLine(const Offset(18, 90), const Offset(85, 90), support);
      case Exercise.standingKneeRaise:
        head = const Offset(49, 17);
        shoulder = const Offset(47, 28);
        hip = const Offset(47, 54);
        elbow = const Offset(43, 40);
        wrist = const Offset(50, 47);
        knee = hip + Offset.fromDirection(math.pi / 2 - 1.65 * phase, 16);
        ankle = knee + Offset.fromDirection(math.pi / 2 + .32 * phase, 16);
        foot = ankle + const Offset(8, 1);
        const supportKnee = Offset(42, 70);
        const supportAnkle = Offset(41, 86);
        canvas.drawLine(hip, supportKnee, support);
        canvas.drawLine(supportKnee, supportAnkle, support);
        canvas.drawLine(supportAnkle, const Offset(47, 87), support);
        canvas.drawLine(const Offset(22, 90), const Offset(77, 90), support);
    }

    void limb(List<Offset> joints) {
      for (var i = 1; i < joints.length; i++) {
        canvas.drawLine(joints[i - 1], joints[i], bones);
      }
    }

    limb([head, shoulder, hip, knee, ankle, foot]);
    limb([shoulder, elbow, wrist]);
    final fill = Paint()..color = ink;
    canvas.drawCircle(head, 5.7, fill);
    canvas.restore();
  }

  // Intersect the upper-arm and forearm arcs so a planted hand stays fixed.
  Offset _bentElbow(Offset shoulder, Offset wrist, double length, int side) {
    final span = wrist - shoulder;
    final bend = math.sqrt(
      math.max(0, length * length - span.distanceSquared / 4),
    );
    final normal = Offset(span.dy, -span.dx) / span.distance;
    return shoulder + span / 2 + normal * (bend * side);
  }

  @override
  bool shouldRepaint(_DemoPainter old) =>
      old.exercise != exercise || old.animation != animation || old.ink != ink;
}
