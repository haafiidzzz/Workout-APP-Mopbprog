import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'body_pose.dart';
import 'one_euro_filter.dart';

/// Exercises the tracker understands. [name] matches
/// `workout_sessions.exercise_type`.
enum Exercise {
  pushUp,
  pullUp,
  sitUp,
  squat,
  plank,
  jumpingJack,
  gluteBridge,
  bicepsCurl,
  kneePushUp,
  splitSquat,
  standingKneeRaise;

  bool get isHold => this == Exercise.plank;
  bool get usesPortrait =>
      this == Exercise.pullUp ||
      this == Exercise.squat ||
      this == Exercise.jumpingJack ||
      this == Exercise.bicepsCurl ||
      this == Exercise.splitSquat ||
      this == Exercise.standingKneeRaise;
}

/// Whether the current pose can be judged, and how.
enum PoseAssessment {
  /// Required body parts are hidden, out of frame, or the user is not in the
  /// exercise position yet. Counting and posture checks are on hold.
  notReadable,

  /// Pose is readable and no posture fault is confirmed.
  good,

  /// A specific, detectable posture fault is confirmed.
  needsCorrection,
}

/// Progress through one repetition.
enum RepPhase {
  /// Waiting for a stable start position before counting.
  waitingForStart,

  /// Holding the start position (arms/legs extended).
  start,

  /// Moving away from the start position, bottom not reached yet.
  moving,

  /// Reached the bottom/top of the movement; returning completes the rep.
  bottom,
}

enum CueKind {
  /// Camera / body placement guidance; the pose cannot be judged yet.
  guidance,

  /// A posture fault that is confirmed over several frames.
  posture,

  /// Range-of-motion feedback emitted once when a cycle is incomplete.
  range,
}

/// One specific instruction shown on screen and spoken by the voice coach.
enum CoachCue {
  // Guidance.
  showFullBody(CueKind.guidance, 'Step back so your whole body is in view'),
  showUpperBody(CueKind.guidance, 'Show your arms and shoulders to the camera'),
  getIntoPushUpPosition(CueKind.guidance, 'Get into a push-up position'),
  hangFromBar(CueKind.guidance, 'Hang from the bar with your arms overhead'),
  lieDownToStart(CueKind.guidance, 'Lie down with your knees bent to start'),
  standToStart(CueKind.guidance, 'Stand up straight to start'),
  getIntoPlankPosition(CueKind.guidance, 'Get into a plank position'),
  faceCamera(CueKind.guidance, 'Face the camera with your whole body in view'),
  lieDownForBridge(CueKind.guidance, 'Lie on your back with feet on the floor'),
  getIntoKneePushUpPosition(
    CueKind.guidance,
    'Place your knees and hands on the floor',
  ),
  takeSplitStance(
    CueKind.guidance,
    'Put one foot forward and keep both feet in view',
  ),

  // Posture faults.
  keepBackStraight(CueKind.posture, 'Keep your back straight'),
  lowerHips(CueKind.posture, 'Lower your hips in line with your body'),
  liftHips(CueKind.posture, 'Lift your hips in line with your shoulders'),
  reduceSwing(CueKind.posture, 'Reduce your body swing'),
  keepKneesBent(CueKind.posture, 'Keep your knees bent'),
  keepChestUp(CueKind.posture, 'Keep your chest up'),
  raiseArmsOverhead(CueKind.posture, 'Raise both arms overhead'),
  openFeetWider(CueKind.posture, 'Move your feet farther apart'),
  keepShouldersDown(CueKind.posture, 'Keep your shoulders on the floor'),
  keepElbowsAtSides(CueKind.posture, 'Keep your elbows close to your sides'),
  bendRaisedKnee(CueKind.posture, 'Bend the knee as you lift it'),

  // Range of motion.
  goLower(CueKind.range, 'Go lower'),
  pushAllTheWayUp(CueKind.range, 'Push all the way up'),
  pullHigher(CueKind.range, 'Pull higher'),
  returnToHang(CueKind.range, 'Lower back to your hanging position'),
  straightenArms(CueKind.range, 'Straighten your arms at the bottom'),
  comeAllTheWayUp(CueKind.range, 'Come all the way up'),
  returnToStart(CueKind.range, 'Return to the start position before repeating'),
  squatLower(CueKind.range, 'Squat lower'),
  standTall(CueKind.range, 'Stand tall before the next rep'),
  finishOpeningJack(CueKind.range, 'Open your feet and raise both arms'),
  closeJack(CueKind.range, 'Bring your feet together and lower your arms'),
  raiseBridgeHips(
    CueKind.range,
    'Bring your hips in line with shoulders and knees',
  ),
  lowerBridgeHips(CueKind.range, 'Lower your hips to the starting position'),
  curlHigher(CueKind.range, 'Curl your hand a little higher'),
  splitSquatLower(CueKind.range, 'Lower your hips a little farther'),
  raiseKneeHigher(CueKind.range, 'Lift your knee closer to hip height'),
  plantBothFeet(CueKind.range, 'Return your foot to the floor');

  const CoachCue(this.kind, this.message);

  final CueKind kind;
  final String message;
}

enum CalibrationPosition { extended, bent }

/// Result of analysing one frame.
@immutable
class ExerciseFrame {
  const ExerciseFrame({
    required this.assessment,
    required this.phase,
    required this.cue,
    required this.cueSerial,
    required this.repCounted,
    required this.holdValid,
    required this.angle,
  });

  final PoseAssessment assessment;
  final RepPhase phase;

  /// The single most important instruction right now, or null.
  final CoachCue? cue;

  /// Increments whenever a new range cue is emitted, so the same cue can be
  /// spoken again on a later rep.
  final int cueSerial;

  /// True on the frame where a valid repetition was completed.
  final bool repCounted;

  /// Plank: whether this frame counts towards hold time.
  final bool holdValid;

  /// Smoothed primary joint angle in degrees, when measurable.
  final double? angle;
}

typedef _Joint = (BodyLandmark, BodyLandmark, BodyLandmark);

BodyLandmark _s(BodySide side, BodyLandmark left, BodyLandmark right) =>
    side == BodySide.left ? left : right;

BodyLandmark _shoulder(BodySide s) =>
    _s(s, BodyLandmark.leftShoulder, BodyLandmark.rightShoulder);
BodyLandmark _elbow(BodySide s) =>
    _s(s, BodyLandmark.leftElbow, BodyLandmark.rightElbow);
BodyLandmark _wrist(BodySide s) =>
    _s(s, BodyLandmark.leftWrist, BodyLandmark.rightWrist);
BodyLandmark _hip(BodySide s) =>
    _s(s, BodyLandmark.leftHip, BodyLandmark.rightHip);
BodyLandmark _knee(BodySide s) =>
    _s(s, BodyLandmark.leftKnee, BodyLandmark.rightKnee);
BodyLandmark _ankle(BodySide s) =>
    _s(s, BodyLandmark.leftAnkle, BodyLandmark.rightAnkle);
BodySide _otherSide(BodySide s) =>
    s == BodySide.left ? BodySide.right : BodySide.left;

/// Rule set for one exercise. Thresholds are starting points from the design
/// doc and must be validated on devices; calibration overrides the angles.
class _Rules {
  const _Rules({
    required this.required,
    required this.notVisibleCue,
    this.primary,
    this.reverseAngle = false,
    this.extended = 0,
    this.flexed = 0,
    this.shallowCue,
    this.incompleteReturnCue,
  });

  final List<BodyLandmark> Function(BodySide side) required;
  final CoachCue notVisibleCue;
  final _Joint Function(BodySide side)? primary;
  final bool reverseAngle;

  /// Angle at or above which the joint counts as in the start position.
  final double extended;

  /// Angle at or below which the joint counts as at the bottom.
  final double flexed;

  final CoachCue? shallowCue;
  final CoachCue? incompleteReturnCue;
}

final Map<Exercise, _Rules> _rules = {
  Exercise.pushUp: _Rules(
    required: (s) => [_shoulder(s), _elbow(s), _wrist(s), _hip(s)],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_shoulder(s), _elbow(s), _wrist(s)),
    extended: 150,
    flexed: 100,
    shallowCue: CoachCue.goLower,
    incompleteReturnCue: CoachCue.pushAllTheWayUp,
  ),
  Exercise.pullUp: _Rules(
    required: (s) => [_shoulder(s), _elbow(s), _wrist(s)],
    notVisibleCue: CoachCue.showUpperBody,
    primary: (s) => (_shoulder(s), _elbow(s), _wrist(s)),
    extended: 125,
    flexed: 100,
    shallowCue: CoachCue.pullHigher,
    incompleteReturnCue: CoachCue.returnToHang,
  ),
  Exercise.sitUp: _Rules(
    required: (s) => [_shoulder(s), _hip(s), _knee(s)],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_shoulder(s), _hip(s), _knee(s)),
    extended: 125,
    flexed: 85,
    shallowCue: CoachCue.comeAllTheWayUp,
    incompleteReturnCue: CoachCue.returnToStart,
  ),
  Exercise.squat: _Rules(
    required: (s) => [_shoulder(s), _hip(s), _knee(s), _ankle(s)],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_hip(s), _knee(s), _ankle(s)),
    extended: 155,
    flexed: 110,
    shallowCue: CoachCue.squatLower,
    incompleteReturnCue: CoachCue.standTall,
  ),
  Exercise.plank: _Rules(
    required: (s) => [_shoulder(s), _hip(s)],
    notVisibleCue: CoachCue.showFullBody,
  ),
  Exercise.jumpingJack: _Rules(
    required: (_) => const [
      BodyLandmark.leftShoulder,
      BodyLandmark.rightShoulder,
      BodyLandmark.leftWrist,
      BodyLandmark.rightWrist,
      BodyLandmark.leftHip,
      BodyLandmark.rightHip,
      BodyLandmark.leftAnkle,
      BodyLandmark.rightAnkle,
    ],
    notVisibleCue: CoachCue.showFullBody,
    extended: 148,
    flexed: 35,
    shallowCue: CoachCue.finishOpeningJack,
    incompleteReturnCue: CoachCue.closeJack,
  ),
  Exercise.gluteBridge: _Rules(
    required: (s) => [_shoulder(s), _hip(s), _knee(s), _ankle(s)],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_shoulder(s), _hip(s), _knee(s)),
    reverseAngle: true,
    extended: 35,
    flexed: 20,
    shallowCue: CoachCue.raiseBridgeHips,
    incompleteReturnCue: CoachCue.lowerBridgeHips,
  ),
  Exercise.bicepsCurl: _Rules(
    required: (s) => [_shoulder(s), _elbow(s), _wrist(s), _hip(s)],
    notVisibleCue: CoachCue.showUpperBody,
    primary: (s) => (_shoulder(s), _elbow(s), _wrist(s)),
    extended: 150,
    flexed: 70,
    shallowCue: CoachCue.curlHigher,
    incompleteReturnCue: CoachCue.straightenArms,
  ),
  Exercise.kneePushUp: _Rules(
    required: (s) => [
      _shoulder(s),
      _elbow(s),
      _wrist(s),
      _hip(s),
      _knee(s),
      _ankle(s),
    ],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_shoulder(s), _elbow(s), _wrist(s)),
    extended: 150,
    flexed: 100,
    shallowCue: CoachCue.goLower,
    incompleteReturnCue: CoachCue.pushAllTheWayUp,
  ),
  Exercise.splitSquat: _Rules(
    required: (s) => [
      _shoulder(s),
      _hip(s),
      _knee(s),
      _ankle(s),
      _ankle(_otherSide(s)),
    ],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_hip(s), _knee(s), _ankle(s)),
    extended: 150,
    flexed: 108,
    shallowCue: CoachCue.splitSquatLower,
    incompleteReturnCue: CoachCue.standTall,
  ),
  Exercise.standingKneeRaise: _Rules(
    required: (s) => [
      _shoulder(s),
      _hip(s),
      _knee(s),
      _ankle(s),
      _ankle(_otherSide(s)),
    ],
    notVisibleCue: CoachCue.showFullBody,
    primary: (s) => (_shoulder(s), _hip(s), _knee(s)),
    extended: 155,
    flexed: 105,
    shallowCue: CoachCue.raiseKneeHigher,
    incompleteReturnCue: CoachCue.plantBothFeet,
  ),
};

class _JackPose {
  _JackPose(BodyPose pose)
    : leftArm = pose.jointAngle(
        _hip(BodySide.left),
        _shoulder(BodySide.left),
        _wrist(BodySide.left),
      ),
      rightArm = pose.jointAngle(
        _hip(BodySide.right),
        _shoulder(BodySide.right),
        _wrist(BodySide.right),
      ),
      stance =
          (pose.xOf(BodyLandmark.leftAnkle) - pose.xOf(BodyLandmark.rightAnkle))
              .abs() /
          (pose.xOf(BodyLandmark.leftShoulder) -
                  pose.xOf(BodyLandmark.rightShoulder))
              .abs();

  final double leftArm;
  final double rightArm;
  final double stance;

  double get angle {
    final armOpening = (leftArm + rightArm) / 360;
    final footOpening = ((stance - .85) / .75).clamp(0.0, 1.0);
    return 180 - 90 * (armOpening + footOpening);
  }

  bool get closed => stance <= 1.12 && math.max(leftArm, rightArm) <= 40;
  bool get open => stance >= 1.48 && math.min(leftArm, rightArm) >= 125;

  CoachCue? get fault {
    if (stance >= 1.45 && math.min(leftArm, rightArm) < 110) {
      return CoachCue.raiseArmsOverhead;
    }
    if (math.max(leftArm, rightArm) >= 130 && stance < 1.25) {
      return CoachCue.openFeetWider;
    }
    return null;
  }
}

/// Turns a stream of poses into rep counts, plank hold time, posture status
/// and coaching cues, using the same rules for every camera screen.
class ExerciseTracker {
  ExerciseTracker(this.exercise);

  final Exercise exercise;
  _Rules get _r => _rules[exercise]!;

  // Tunables.
  static const int stableFrames = 3;
  static const int lossToleranceMs = 600;
  static const int postureConfirmMs = 350;
  static const int postureClearMs = 300;
  static const int minRepMs = 450;
  static const int rangeCueDisplayMs = 2500;
  static const int maxHoldGapMs = 400;

  final _angleFilter = OneEuroFilter();

  // Calibration.
  double? _calExtended;
  double? _calFlexed;
  CalibrationPosition? _capturing;
  final List<double> _samples = [];
  double? _capturedExtended;
  double? _capturedBent;

  // Pull-up starts from the user's own hanging position. Leave room for
  // bent elbows on the return and require at least 25° of bend on the way up.
  double get extendedThreshold {
    final hangAngle = _pullUpHangAngle;
    return _calExtended ??
        (hangAngle == null ? _r.extended : (hangAngle - 15).clamp(120, 145));
  }

  double get flexedThreshold {
    final hangAngle = _pullUpHangAngle;
    return _calFlexed ??
        (hangAngle == null ? _r.flexed : math.min(hangAngle - 25, 130));
  }

  bool get hasCalibration => _calExtended != null && _calFlexed != null;
  bool get supportsCalibration => _r.primary != null;

  // Tracking state.
  BodySide _side = BodySide.left;
  int? _lastReadableMs;
  RepPhase _phase = RepPhase.waitingForStart;
  int _stableCount = 0;
  RepPhase? _pending;
  double _cycleMin = 180;
  double _maxSinceBottom = 0;
  bool _reboundFromBottom = false;
  int _cycleStartMs = 0;
  bool _cycleValid = true;
  double? _pullUpHangAngle;

  // Posture confirmation.
  CoachCue? _rawFault;
  int? _rawFaultSinceMs;
  CoachCue? _confirmedFault;
  int? _faultAbsentSinceMs;

  // Range cue shown for a short time.
  CoachCue? _rangeCue;
  int _rangeCueUntilMs = 0;
  int _cueSerial = 0;

  // Pull-up swing history: (timestamp, normalized hip offset).
  final List<(int, double)> _swing = [];

  // Plank hold.
  int _holdMs = 0;
  int? _lastHoldFrameMs;
  int _goodHoldFrames = 0;

  int reps = 0;
  int get holdMilliseconds => _holdMs;
  int get holdSeconds => _holdMs ~/ 1000;
  RepPhase get phase => _phase;

  /// Clears counts and cycle state for a new session (keeps calibration).
  void resetSession() {
    reps = 0;
    _holdMs = 0;
    resetTracking();
  }

  /// Starts tracking again after the camera changes or the session is paused.
  /// Keeps the recorded counts and calibration.
  void resetTracking() {
    _lastReadableMs = null;
    _lastHoldFrameMs = null;
    _goodHoldFrames = 0;
    _resetCycle();
    _clearFault();
    _rangeCue = null;
    _swing.clear();
    _angleFilter.reset();
  }

  void _resetCycle() {
    _phase = RepPhase.waitingForStart;
    _stableCount = 0;
    _pending = null;
    _cycleValid = true;
    _reboundFromBottom = false;
    _pullUpHangAngle = null;
  }

  void _clearFault() {
    _rawFault = null;
    _rawFaultSinceMs = null;
    _confirmedFault = null;
    _faultAbsentSinceMs = null;
  }

  /// Analyses one frame. Pass `pose: null` when no person was found.
  /// Reps and hold time only accumulate while [counting] is true.
  ExerciseFrame update(
    BodyPose? pose, {
    required int timestampMs,
    bool counting = true,
  }) {
    final t = pose?.timestampMs ?? timestampMs;
    var repCounted = false;

    final guidance = pose == null ? _r.notVisibleCue : _readability(pose);
    if (guidance != null) {
      _onNotReadable(t);
      return _frame(
        PoseAssessment.notReadable,
        guidance,
        repCounted: false,
        holdValid: false,
        angle: null,
      );
    }
    final p = pose!;
    final lastReadable = _lastReadableMs;
    if (lastReadable != null && t - lastReadable > lossToleranceMs) {
      // A gap without any callbacks is also a break in the exercise cycle.
      _onNotReadable(t);
    }
    _lastReadableMs = t;

    // Posture fault, confirmed over time with hysteresis.
    final jack = exercise == Exercise.jumpingJack ? _JackPose(p) : null;
    _updateFault(_postureFault(p, jack), t);

    double? angle;
    final joint = _r.primary?.call(_side);
    final rawAngle = joint == null
        ? jack?.angle
        : p.jointAngle(joint.$1, joint.$2, joint.$3);
    if (rawAngle != null) {
      angle = _angleFilter.filter(
        _r.reverseAngle ? 180 - rawAngle : rawAngle,
        t,
      );
      if (_capturing != null) _samples.add(angle);
      final lift = exercise == Exercise.standingKneeRaise ? _footLift(p) : null;
      final previousPhase = _phase;
      repCounted = _advanceCycle(
        angle,
        t,
        counting: counting,
        canStart: jack?.closed ?? (lift == null || lift < .15),
        canReachBottom: jack?.open ?? (lift == null || lift > .25),
      );
      if (exercise == Exercise.pullUp &&
          !hasCalibration &&
          _phase == RepPhase.start) {
        _pullUpHangAngle = previousPhase == RepPhase.start
            ? math.max(_pullUpHangAngle ?? angle, angle)
            : math.max(_r.extended, angle);
      }
    }

    var holdValid = false;
    if (exercise.isHold) {
      _goodHoldFrames = _confirmedFault == null ? _goodHoldFrames + 1 : 0;
      holdValid = _goodHoldFrames >= stableFrames;
      if (counting && holdValid) {
        final last = _lastHoldFrameMs;
        if (last != null && t > last) {
          _holdMs += math.min(t - last, maxHoldGapMs);
        }
        _lastHoldFrameMs = t;
      } else {
        _lastHoldFrameMs = null;
      }
    }

    return _frame(
      _confirmedFault == null
          ? PoseAssessment.good
          : PoseAssessment.needsCorrection,
      _confirmedFault,
      repCounted: repCounted,
      holdValid: holdValid,
      angle: angle,
    );
  }

  ExerciseFrame _frame(
    PoseAssessment assessment,
    CoachCue? primaryCue, {
    required bool repCounted,
    required bool holdValid,
    required double? angle,
  }) {
    final now = _lastReadableMs ?? 0;
    final range = _rangeCue != null && now <= _rangeCueUntilMs
        ? _rangeCue
        : null;
    return ExerciseFrame(
      assessment: assessment,
      phase: _phase,
      cue: primaryCue ?? range,
      cueSerial: _cueSerial,
      repCounted: repCounted,
      holdValid: holdValid,
      angle: angle,
    );
  }

  void _onNotReadable(int t) {
    _goodHoldFrames = 0;
    _lastHoldFrameMs = null;
    final last = _lastReadableMs;
    // Brief dropouts keep the cycle; a longer loss discards it and waits
    // for the start position again.
    if (last == null || t - last > lossToleranceMs) {
      if (_phase != RepPhase.waitingForStart) _resetCycle();
      _angleFilter.reset();
      _clearFault();
      _swing.clear();
    }
  }

  /// Returns a guidance cue when the pose cannot be judged yet.
  CoachCue? _readability(BodyPose p) {
    _chooseSide(p);
    if (!p.allVisible(_r.required(_side))) return _r.notVisibleCue;

    final s = _side;
    switch (exercise) {
      case Exercise.pushUp:
        final foot = _foot(p, s);
        if (foot == null) return CoachCue.showFullBody;
        if (p.inclineFromHorizontal(_shoulder(s), foot) > 45) {
          return CoachCue.getIntoPushUpPosition;
        }
      case Exercise.pullUp:
        // Hanging or pulling: wrists stay above the shoulders.
        if (p[_wrist(s)].y > p[_shoulder(s)].y) return CoachCue.hangFromBar;
      case Exercise.sitUp:
        // Lying with bent knees: the thigh is far from vertical.
        if (p.inclineFromHorizontal(_hip(s), _knee(s)) > 70) {
          return CoachCue.lieDownToStart;
        }
      case Exercise.squat:
        if (p[_shoulder(s)].y >= p[_hip(s)].y ||
            p[_ankle(s)].y <= p[_knee(s)].y) {
          return CoachCue.standToStart;
        }
      case Exercise.kneePushUp:
        if (p.inclineFromHorizontal(_shoulder(s), _knee(s)) > 45) {
          return CoachCue.getIntoKneePushUpPosition;
        }
      case Exercise.splitSquat:
        if (p[_shoulder(s)].y >= p[_hip(s)].y) return CoachCue.standToStart;
        final footSpacing = (p.xOf(_ankle(s)) - p.xOf(_ankle(_otherSide(s))))
            .abs();
        final legLength =
            p.distance(_hip(s), _knee(s)) + p.distance(_knee(s), _ankle(s));
        if (legLength < 1e-6 || footSpacing < legLength * .32) {
          return CoachCue.takeSplitStance;
        }
      case Exercise.standingKneeRaise:
        if (p[_shoulder(s)].y >= p[_hip(s)].y) return CoachCue.standToStart;
      case Exercise.plank:
        final foot = _foot(p, s);
        if (foot == null) return CoachCue.showFullBody;
        if (p.inclineFromHorizontal(_shoulder(s), foot) > 35) {
          return CoachCue.getIntoPlankPosition;
        }
      case Exercise.jumpingJack:
        final shoulderWidth =
            (p.xOf(BodyLandmark.leftShoulder) -
                    p.xOf(BodyLandmark.rightShoulder))
                .abs();
        final torso = p.distance(_shoulder(s), _hip(s));
        if (torso < 1e-6 ||
            shoulderWidth < torso * .42 ||
            p[_shoulder(s)].y >= p[_hip(s)].y ||
            p[_hip(s)].y >= p[_ankle(s)].y) {
          return CoachCue.faceCamera;
        }
      case Exercise.gluteBridge:
        if (p.inclineFromHorizontal(_shoulder(s), _ankle(s)) > 32 ||
            p[_knee(s)].y >= p[_ankle(s)].y) {
          return CoachCue.lieDownForBridge;
        }
      case Exercise.bicepsCurl:
        if (p[_shoulder(s)].y >= p[_hip(s)].y ||
            p.inclineFromHorizontal(_shoulder(s), _hip(s)) < 48) {
          return CoachCue.standToStart;
        }
    }
    return null;
  }

  /// Ankle if visible, otherwise knee, to judge the body line.
  BodyLandmark? _foot(BodyPose p, BodySide s) {
    if (p.isVisible(_ankle(s))) return _ankle(s);
    if (p.isVisible(_knee(s))) return _knee(s);
    return null;
  }

  double _footLift(BodyPose p) {
    final shin = p.distance(_knee(_side), _ankle(_side));
    if (shin < 1e-6) return 0;
    return (p[_ankle(_otherSide(_side))].y - p[_ankle(_side)].y) / shin;
  }

  /// Picks the body side facing the camera, sticking with it unless the
  /// other side is clearly better, so angles do not jump between sides.
  void _chooseSide(BodyPose p) {
    final other = _otherSide(_side);
    final currentLandmarks = _r.required(_side);
    final otherLandmarks = _r.required(other);
    final otherIsClearer =
        p.meanVisibility(otherLandmarks) >
        p.meanVisibility(currentLandmarks) + 0.12;
    if (exercise == Exercise.pullUp) {
      // Use the same elbow throughout a cycle, including brief occlusions.
      if (_phase != RepPhase.waitingForStart ||
          !p.allVisible(otherLandmarks) ||
          (p.allVisible(currentLandmarks) && !otherIsClearer)) {
        return;
      }
      _swing.clear();
    } else if (!otherIsClearer) {
      return;
    }
    _side = other;
    _angleFilter.reset();
    if (exercise == Exercise.pullUp ||
        exercise == Exercise.splitSquat ||
        exercise == Exercise.standingKneeRaise) {
      _resetCycle();
    }
  }

  /// Raw (unconfirmed) posture fault for this frame.
  CoachCue? _postureFault(BodyPose p, _JackPose? jack) {
    final s = _side;
    final active = _confirmedFault;
    switch (exercise) {
      case Exercise.pushUp:
      case Exercise.kneePushUp:
      case Exercise.plank:
        final kneePushUp = exercise == Exercise.kneePushUp;
        if (kneePushUp) {
          final kneeAngle = p.jointAngle(_hip(s), _knee(s), _ankle(s));
          final limit = active == CoachCue.keepKneesBent ? 135 : 145;
          if (kneeAngle > limit) return CoachCue.keepKneesBent;
        }
        final foot = kneePushUp ? _knee(s) : _foot(p, s)!;
        final line = p.jointAngle(_shoulder(s), _hip(s), foot);
        final limit = exercise == Exercise.plank ? 158.0 : 155.0;
        // Hysteresis: once flagged, require a clearly straight line to clear.
        final threshold = active != null ? limit + 6 : limit;
        if (line >= threshold) return null;
        final sagging = p.offsetBelowLine(_shoulder(s), _hip(s), foot) > 0;
        if (!exercise.isHold) {
          return sagging ? CoachCue.keepBackStraight : CoachCue.lowerHips;
        }
        return sagging ? CoachCue.liftHips : CoachCue.lowerHips;
      case Exercise.pullUp:
        if (!p.isVisible(_hip(s))) {
          _swing.clear();
          return null;
        }
        final torso = p.distance(_shoulder(s), _hip(s));
        if (torso < 1e-6) return null;
        final offset = (p.xOf(_hip(s)) - p.xOf(_shoulder(s))) / torso;
        final t = p.timestampMs;
        _swing.add((t, offset));
        _swing.removeWhere((e) => t - e.$1 > 1500);
        if (_swing.length < 4) return null;
        final values = _swing.map((e) => e.$2);
        final range = values.reduce(math.max) - values.reduce(math.min);
        final threshold = active != null ? 0.2 : 0.3;
        return range > threshold ? CoachCue.reduceSwing : null;
      case Exercise.sitUp:
        if (!p.isVisible(_ankle(s))) return null;
        final knee = p.jointAngle(_hip(s), _knee(s), _ankle(s));
        final threshold = active != null ? 145.0 : 155.0;
        return knee > threshold ? CoachCue.keepKneesBent : null;
      case Exercise.squat:
      case Exercise.splitSquat:
        if (_phase == RepPhase.waitingForStart || _phase == RepPhase.start) {
          return null;
        }
        final torso = p.inclineFromHorizontal(_hip(s), _shoulder(s));
        final threshold = active != null ? 42.0 : 35.0;
        return torso < threshold ? CoachCue.keepChestUp : null;
      case Exercise.jumpingJack:
        return jack!.fault;
      case Exercise.gluteBridge:
        final torso = p.distance(_shoulder(s), _hip(s));
        final shouldersRise = p[_ankle(s)].y - p[_shoulder(s)].y;
        final shoulderLimit = active == CoachCue.keepShouldersDown ? .32 : .45;
        if (torso > 1e-6 && shouldersRise > torso * shoulderLimit) {
          return CoachCue.keepShouldersDown;
        }
        final knee = p.jointAngle(_hip(s), _knee(s), _ankle(s));
        final kneeLimit = active == CoachCue.keepKneesBent ? 142 : 152;
        return knee > kneeLimit ? CoachCue.keepKneesBent : null;
      case Exercise.bicepsCurl:
        final upperArm = p.jointAngle(_hip(s), _shoulder(s), _elbow(s));
        final limit = active == CoachCue.keepElbowsAtSides ? 25 : 38;
        return upperArm > limit ? CoachCue.keepElbowsAtSides : null;
      case Exercise.standingKneeRaise:
        final torso = p.inclineFromHorizontal(_hip(s), _shoulder(s));
        if (torso < (active == CoachCue.keepChestUp ? 72 : 65)) {
          return CoachCue.keepChestUp;
        }
        final hip = p.jointAngle(_shoulder(s), _hip(s), _knee(s));
        final knee = p.jointAngle(_hip(s), _knee(s), _ankle(s));
        final limit = active == CoachCue.bendRaisedKnee ? 125 : 140;
        return hip < 135 && knee > limit ? CoachCue.bendRaisedKnee : null;
    }
  }

  void _updateFault(CoachCue? raw, int t) {
    if (raw != null) {
      _faultAbsentSinceMs = null;
      if (raw != _rawFault) {
        _rawFault = raw;
        _rawFaultSinceMs = t;
      }
      if (_confirmedFault != raw && t - _rawFaultSinceMs! >= postureConfirmMs) {
        _confirmedFault = raw;
      }
    } else {
      _rawFault = null;
      _rawFaultSinceMs = null;
      if (_confirmedFault != null) {
        _faultAbsentSinceMs ??= t;
        if (t - _faultAbsentSinceMs! >= postureClearMs) {
          _confirmedFault = null;
          _faultAbsentSinceMs = null;
        }
      }
    }
    // Keep swing feedback for pull-ups while counting completed cycles.
    if (_repHasBlockingFault &&
        (_phase == RepPhase.moving || _phase == RepPhase.bottom)) {
      _cycleValid = false;
    }
  }

  bool get _repHasBlockingFault =>
      _confirmedFault != null && _confirmedFault != CoachCue.reduceSwing;

  bool _stable(RepPhase target, bool condition) {
    if (!condition) {
      if (_pending == target) {
        _pending = null;
        _stableCount = 0;
      }
      return false;
    }
    if (_pending != target) {
      _pending = target;
      _stableCount = 1;
    } else {
      _stableCount++;
    }
    final requiredFrames =
        exercise == Exercise.pullUp && target == RepPhase.bottom
        ? 2
        : stableFrames;
    if (_stableCount >= requiredFrames) {
      _pending = null;
      _stableCount = 0;
      return true;
    }
    return false;
  }

  void _emitRange(CoachCue? cue, int t) {
    if (cue == null) return;
    _rangeCue = cue;
    _rangeCueUntilMs = t + rangeCueDisplayMs;
    _cueSerial++;
  }

  /// Advances the rep state machine; returns true when a rep is counted.
  bool _advanceCycle(
    double angle,
    int t, {
    required bool counting,
    required bool canStart,
    required bool canReachBottom,
  }) {
    final e = extendedThreshold;
    final f = flexedThreshold;
    final atStart = canStart && angle >= e;
    final atBottom = canReachBottom && angle <= f;
    final departure = math.min(12.0, (e - f) / 3);
    // A bridge can have a useful range in less than 25 degrees.
    final excursion = e - f < 30 ? (e - f) * .4 : 25.0;
    switch (_phase) {
      case RepPhase.waitingForStart:
        if (_stable(RepPhase.start, atStart)) _phase = RepPhase.start;
      case RepPhase.start:
        if (angle < e - departure) {
          _phase = RepPhase.moving;
          _cycleMin = angle;
          _cycleStartMs = t;
          _cycleValid = !_repHasBlockingFault;
          _reboundFromBottom = false;
        }
      case RepPhase.moving:
        _cycleMin = math.min(_cycleMin, angle);
        if (_stable(RepPhase.bottom, atBottom)) {
          _phase = RepPhase.bottom;
          _maxSinceBottom = angle;
        } else if (_stable(RepPhase.start, atStart)) {
          // Came back without reaching the bottom: a partial repetition.
          if (_cycleMin <= e - excursion) _emitRange(_r.shallowCue, t);
          _phase = RepPhase.start;
        }
      case RepPhase.bottom:
        _maxSinceBottom = math.max(_maxSinceBottom, angle);
        if (_maxSinceBottom >= f + excursion && atBottom) {
          if (!_reboundFromBottom) {
            // Went partway back and down again without finishing the rep.
            _reboundFromBottom = true;
            _cycleValid = false;
            _emitRange(_r.incompleteReturnCue, t);
          }
          _maxSinceBottom = angle;
        }
        if (_stable(RepPhase.start, atStart)) {
          _phase = RepPhase.start;
          final valid = _cycleValid && t - _cycleStartMs >= minRepMs;
          _cycleValid = true;
          if (valid && counting) {
            reps++;
            return true;
          }
        }
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Calibration
  // ---------------------------------------------------------------------------

  void beginCalibration(CalibrationPosition position) {
    _capturing = position;
    _samples.clear();
  }

  /// Ends the capture and returns how many usable samples were collected.
  int endCalibration() {
    final position = _capturing;
    _capturing = null;
    if (position == null || _samples.length < 5) return _samples.length;
    final sorted = [..._samples]..sort();
    final median = sorted[sorted.length ~/ 2];
    if (position == CalibrationPosition.extended) {
      _capturedExtended = median;
    } else {
      _capturedBent = median;
    }
    return _samples.length;
  }

  bool get hasExtendedCapture => _capturedExtended != null;
  bool get hasBentCapture => _capturedBent != null;

  /// Applies both captured positions; false when they are too similar.
  bool applyCalibration() {
    final ext = _capturedExtended, bent = _capturedBent;
    if (ext == null || bent == null) return false;
    final thresholds = calibrationThresholds(
      extendedAngle: ext,
      bentAngle: bent,
    );
    if (thresholds == null) {
      _capturedBent = null;
      return false;
    }
    _calExtended = thresholds.extended;
    _calFlexed = thresholds.bent;
    resetSession();
    return true;
  }

  void clearCalibration() {
    _calExtended = null;
    _calFlexed = null;
    _capturedExtended = null;
    _capturedBent = null;
    _capturing = null;
    _samples.clear();
  }

  /// Thresholds from two captured joint angles: the rep must pass 35% of the
  /// way from bent and return past 75%, leaving room for natural variation.
  static ({double extended, double bent})? calibrationThresholds({
    required double extendedAngle,
    required double bentAngle,
  }) {
    if (!extendedAngle.isFinite ||
        !bentAngle.isFinite ||
        extendedAngle < 0 ||
        extendedAngle > 180 ||
        bentAngle < 0 ||
        bentAngle > 180) {
      return null;
    }
    final range = extendedAngle - bentAngle;
    if (range < 30) return null;
    return (bent: bentAngle + range * 0.35, extended: bentAngle + range * 0.75);
  }
}
