import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/pose/body_pose.dart';
import 'package:pushup/services/pose/exercise_tracker.dart';

typedef P = ({double x, double y});

/// Point at [length] from [joint], rotated [angle] degrees from the direction
/// joint→[from], so the angle at [joint] between [from] and the result is
/// exactly [angle].
P _bend(P from, P joint, double angle, double length, {bool clockwise = true}) {
  final base = math.atan2(from.y - joint.y, from.x - joint.x);
  final a = base + (clockwise ? 1 : -1) * angle * math.pi / 180;
  return (x: joint.x + length * math.cos(a), y: joint.y + length * math.sin(a));
}

PosePoint _pt(P p) => PosePoint(x: p.x, y: p.y);

/// Both sides get the same coordinates, which is what a side view looks like.
BodyPose _pose(Map<String, P> joints, int t) {
  final map = <BodyLandmark, PosePoint>{};
  void both(String name, BodyLandmark l, BodyLandmark r) {
    final p = joints[name];
    if (p == null) return;
    map[l] = _pt(p);
    map[r] = _pt(p);
  }

  both('shoulder', BodyLandmark.leftShoulder, BodyLandmark.rightShoulder);
  both('elbow', BodyLandmark.leftElbow, BodyLandmark.rightElbow);
  both('wrist', BodyLandmark.leftWrist, BodyLandmark.rightWrist);
  both('hip', BodyLandmark.leftHip, BodyLandmark.rightHip);
  both('knee', BodyLandmark.leftKnee, BodyLandmark.rightKnee);
  both('ankle', BodyLandmark.leftAnkle, BodyLandmark.rightAnkle);
  return BodyPose.fromMap(map, timestampMs: t);
}

/// Horizontal push-up body with the given elbow angle; [hipDrop] moves the
/// hip down (sag) or up (pike, negative).
BodyPose _pushUp(double elbow, int t, {double hipDrop = 0}) {
  const shoulder = (x: 0.30, y: 0.50);
  final elbowP = (x: 0.30, y: 0.62);
  final wrist = _bend(shoulder, elbowP, elbow, 0.12, clockwise: false);
  return _pose({
    'shoulder': shoulder,
    'elbow': elbowP,
    'wrist': wrist,
    'hip': (x: 0.55, y: 0.50 + hipDrop),
    'ankle': (x: 0.80, y: 0.50),
  }, t);
}

/// Standing person with the given knee angle (side view).
BodyPose _squat(double knee, int t, {double torsoLean = 10}) {
  const ankle = (x: 0.50, y: 0.90);
  const kneeP = (x: 0.50, y: 0.70);
  final hip = _bend(ankle, kneeP, knee, 0.20);
  final lean = torsoLean * math.pi / 180;
  final shoulder = (
    x: hip.x + 0.25 * math.sin(lean),
    y: hip.y - 0.25 * math.cos(lean),
  );
  return _pose({
    'shoulder': shoulder,
    'hip': hip,
    'knee': kneeP,
    'ankle': ankle,
  }, t);
}

BodyPose _replaceJoints(BodyPose pose, Map<BodyLandmark, PosePoint> joints) =>
    BodyPose.fromMap({
      for (final joint in BodyLandmark.values)
        joint: joints[joint] ?? pose[joint],
    }, timestampMs: pose.timestampMs);

BodyPose _kneePushUp(
  double elbow,
  int t, {
  double hipDrop = 0,
  bool straightKnees = false,
}) => _replaceJoints(_pushUp(elbow, t, hipDrop: hipDrop), {
  BodyLandmark.leftKnee: const PosePoint(x: .75, y: .5),
  BodyLandmark.rightKnee: const PosePoint(x: .75, y: .5),
  BodyLandmark.leftAnkle: PosePoint(
    x: straightKnees ? .83 : .77,
    y: straightKnees ? .5 : .36,
  ),
  BodyLandmark.rightAnkle: PosePoint(
    x: straightKnees ? .83 : .77,
    y: straightKnees ? .5 : .36,
  ),
});

BodyPose _splitSquat(double knee, int t, {double torsoLean = 10}) =>
    _replaceJoints(_squat(knee, t, torsoLean: torsoLean), {
      BodyLandmark.rightAnkle: const PosePoint(x: .24, y: .90),
    });

BodyPose _kneeRaise(
  double hipAngle,
  int t, {
  bool straightKnee = false,
  bool footOnGround = false,
}) {
  const hip = (x: .5, y: .52);
  const shoulder = (x: .5, y: .27);
  final knee = _bend(shoulder, hip, hipAngle, .18);
  final ankle = straightKnee
      ? _bend(hip, knee, 180, .18)
      : (x: knee.x, y: footOnGround ? .88 : knee.y + .18);
  final pose = _pose({
    'shoulder': shoulder,
    'hip': hip,
    'knee': knee,
    'ankle': ankle,
  }, t);
  return _replaceJoints(pose, {
    BodyLandmark.rightAnkle: const PosePoint(x: .43, y: .88),
  });
}

/// Lying person with bent knees and the given hip angle.
BodyPose _sitUp(double hipAngle, int t) {
  const hip = (x: 0.50, y: 0.70);
  const knee = (x: 0.65, y: 0.58); // thigh ~39° up from the floor
  final shoulder = _bend(knee, hip, hipAngle, 0.25, clockwise: false);
  return _pose({
    'shoulder': shoulder,
    'hip': hip,
    'knee': knee,
    'ankle': (x: 0.80, y: 0.70),
  }, t);
}

/// Hanging person with the given elbow angle; [hipX] shifts the hips.
BodyPose _pullUp(double elbow, int t, {double hipX = 0.5}) {
  const shoulder = (x: 0.50, y: 0.40);
  const elbowP = (x: 0.50, y: 0.28);
  final wrist = _bend(shoulder, elbowP, elbow, 0.12);
  return _pose({
    'shoulder': shoulder,
    'elbow': elbowP,
    'wrist': (x: wrist.x, y: math.min(wrist.y, 0.30)),
    'hip': (x: hipX, y: 0.70),
  }, t);
}

BodyPose _plank(int t, {double hipDrop = 0}) => _pose({
  'shoulder': (x: 0.30, y: 0.50),
  'elbow': (x: 0.30, y: 0.62),
  'hip': (x: 0.55, y: 0.50 + hipDrop),
  'ankle': (x: 0.80, y: 0.50),
}, t);

BodyPose _jack(double opening, int t, {double? feet, double? rightArm}) {
  const leftShoulder = (x: .385, y: .31);
  const rightShoulder = (x: .615, y: .31);
  const leftHip = (x: .43, y: .55);
  const rightHip = (x: .57, y: .55);
  final halfStance = .09 + .12 * (feet ?? opening);
  return BodyPose.fromMap({
    BodyLandmark.leftShoulder: _pt(leftShoulder),
    BodyLandmark.rightShoulder: _pt(rightShoulder),
    BodyLandmark.leftHip: _pt(leftHip),
    BodyLandmark.rightHip: _pt(rightHip),
    BodyLandmark.leftWrist: _pt(
      _bend(leftHip, leftShoulder, 166 * opening, .24),
    ),
    BodyLandmark.rightWrist: _pt(
      _bend(
        rightHip,
        rightShoulder,
        166 * (rightArm ?? opening),
        .24,
        clockwise: false,
      ),
    ),
    BodyLandmark.leftAnkle: _pt((x: .5 - halfStance, y: .91)),
    BodyLandmark.rightAnkle: _pt((x: .5 + halfStance, y: .91)),
  }, timestampMs: t);
}

BodyPose _bridge(double lift, int t, {double shoulderLift = 0}) => _pose({
  'shoulder': (x: .21, y: .75 - shoulderLift),
  'hip': (x: .45, y: .75 - .14 * lift),
  'knee': (x: .67, y: .52),
  'ankle': (x: .77, y: .75),
}, t);

BodyPose _curl(double angle, int t, {double elbowDrift = 0}) {
  const shoulder = (x: .41, y: .25);
  final elbow = (x: .41 + elbowDrift, y: .41);
  return _pose({
    'shoulder': shoulder,
    'elbow': elbow,
    'wrist': _bend(shoulder, elbow, angle, .13, clockwise: false),
    'hip': (x: .41, y: .59),
  }, t);
}

/// Feeds [frames] poses produced by [build] at 100 ms intervals.
class _Feeder {
  _Feeder(this.tracker);
  final ExerciseTracker tracker;
  int t = 0;
  final cues = <CoachCue>[];
  int counted = 0;

  ExerciseFrame feed(
    BodyPose Function(int t) build,
    int frames, {
    bool counting = true,
  }) {
    late ExerciseFrame f;
    for (var i = 0; i < frames; i++) {
      t += 100;
      f = tracker.update(build(t), timestampMs: t, counting: counting);
      if (f.cue != null) cues.add(f.cue!);
      if (f.repCounted) counted++;
    }
    return f;
  }

  ExerciseFrame lose(int frames) {
    late ExerciseFrame f;
    for (var i = 0; i < frames; i++) {
      t += 100;
      f = tracker.update(null, timestampMs: t);
    }
    return f;
  }

  /// One full rep: start, move to [bottom], come back to [top].
  void rep(
    BodyPose Function(double angle, int t) at, {
    required double top,
    required double bottom,
  }) {
    feed((t) => at(top, t), 6);
    feed((t) => at((top + bottom) / 2, t), 2);
    feed((t) => at(bottom, t), 6);
    feed((t) => at((top + bottom) / 2, t), 2);
    feed((t) => at(top, t), 6);
  }
}

void main() {
  group('knee push-up', () {
    test('counts a full rep and corrects sagging hips', () {
      final f = _Feeder(ExerciseTracker(Exercise.kneePushUp));
      f.rep(_kneePushUp, top: 175, bottom: 80);
      expect(f.tracker.reps, 1);
      f.rep(
        (angle, t) => _kneePushUp(angle, t, hipDrop: .1),
        top: 175,
        bottom: 80,
      );
      expect(f.cues, contains(CoachCue.keepBackStraight));
      expect(f.tracker.reps, 1);
    });

    test('asks for bent knees if the user does a standard push-up', () {
      final f = _Feeder(ExerciseTracker(Exercise.kneePushUp));
      f.rep(
        (angle, t) => _kneePushUp(angle, t, straightKnees: true),
        top: 175,
        bottom: 80,
      );
      expect(f.cues, contains(CoachCue.keepKneesBent));
      expect(f.tracker.reps, 0);
    });
  });

  group('split squat', () {
    test('requires a split stance and counts a full controlled descent', () {
      final f = _Feeder(ExerciseTracker(Exercise.splitSquat));
      final feetTogether = f.feed((t) => _squat(170, t), 6);
      expect(feetTogether.cue, CoachCue.takeSplitStance);
      f.rep(_splitSquat, top: 170, bottom: 90);
      expect(f.tracker.reps, 1);
    });

    test('rejects excessive torso lean and prompts a deeper partial rep', () {
      final f = _Feeder(ExerciseTracker(Exercise.splitSquat));
      f.feed((t) => _splitSquat(170, t), 6);
      f.feed((t) => _splitSquat(90, t, torsoLean: 64), 10);
      f.feed((t) => _splitSquat(170, t), 6);
      expect(f.cues, contains(CoachCue.keepChestUp));
      expect(f.tracker.reps, 0);

      f.rep(_splitSquat, top: 170, bottom: 120);
      expect(f.cues, contains(CoachCue.splitSquatLower));
      expect(f.tracker.reps, 0);
    });
  });

  group('standing knee raise', () {
    test('counts one knee lift followed by a return to the floor', () {
      final f = _Feeder(ExerciseTracker(Exercise.standingKneeRaise));
      f.rep(_kneeRaise, top: 180, bottom: 90);
      expect(f.tracker.reps, 1);
      f.rep(
        (angle, t) => _kneeRaise(angle, t, footOnGround: true),
        top: 180,
        bottom: 90,
      );
      expect(f.tracker.reps, 1);
    });

    test('prompts the user to bend a straight raised knee', () {
      final f = _Feeder(ExerciseTracker(Exercise.standingKneeRaise));
      f.feed((t) => _kneeRaise(180, t), 6);
      f.feed((t) => _kneeRaise(90, t, straightKnee: true), 10);
      f.feed((t) => _kneeRaise(180, t), 6);
      expect(f.cues, contains(CoachCue.bendRaisedKnee));
      expect(f.tracker.reps, 0);
    });
  });

  group('jumping jack', () {
    test('counts opening and closing only with both arms and feet', () {
      final f = _Feeder(ExerciseTracker(Exercise.jumpingJack));
      f.rep(_jack, top: 0, bottom: 1);
      expect(f.counted, 1);

      f.rep((value, t) => _jack(value, t, feet: 0), top: 0, bottom: 1);
      expect(f.counted, 1);
      expect(f.cues, contains(CoachCue.openFeetWider));

      f.rep((value, t) => _jack(value, t, rightArm: 0), top: 0, bottom: 1);
      expect(f.counted, 1);
      expect(f.cues, contains(CoachCue.raiseArmsOverhead));
    });

    test('needs both feet and a front-facing upper body', () {
      final f = _Feeder(ExerciseTracker(Exercise.jumpingJack));
      final missingFoot = f.feed((t) {
        final pose = _jack(0, t);
        return BodyPose.fromMap({
          for (final landmark in BodyLandmark.values)
            if (landmark != BodyLandmark.rightAnkle) landmark: pose[landmark],
        }, timestampMs: t);
      }, 6);
      expect(missingFoot.assessment, PoseAssessment.notReadable);
      expect(missingFoot.cue, CoachCue.showFullBody);
      final sideways = f.feed((t) {
        final pose = _jack(0, t);
        return BodyPose.fromMap({
          for (final landmark in BodyLandmark.values) landmark: pose[landmark],
          BodyLandmark.leftShoulder: const PosePoint(x: .48, y: .31),
          BodyLandmark.rightShoulder: const PosePoint(x: .52, y: .31),
        }, timestampMs: t);
      }, 6);
      expect(sideways.cue, CoachCue.faceCamera);
      expect(f.counted, 0);
    });
  });

  group('glute bridge', () {
    test('counts hips rising to alignment and returning to the floor', () {
      final f = _Feeder(ExerciseTracker(Exercise.gluteBridge));
      f.rep(_bridge, top: 0, bottom: 1);
      expect(f.counted, 1);
      f.rep(_bridge, top: 0, bottom: .35);
      expect(f.counted, 1);
      expect(f.cues, contains(CoachCue.raiseBridgeHips));
    });

    test('flags lifted shoulders and rejects the result', () {
      final f = _Feeder(ExerciseTracker(Exercise.gluteBridge));
      f.feed((t) => _bridge(0, t), 6);
      final frame = f.feed((t) => _bridge(1, t, shoulderLift: .15), 10);
      expect(frame.cue, CoachCue.keepShouldersDown);
      f.feed((t) => _bridge(0, t), 8);
      expect(f.counted, 0);
    });
  });

  group('biceps curl', () {
    test('counts full curls when the elbow stays at the side', () {
      final f = _Feeder(ExerciseTracker(Exercise.bicepsCurl));
      f.rep(_curl, top: 175, bottom: 52);
      expect(f.counted, 1);
    });

    test('flags upper arm drift and discards that curl', () {
      final f = _Feeder(ExerciseTracker(Exercise.bicepsCurl));
      f.feed((t) => _curl(175, t), 6);
      final frame = f.feed((t) => _curl(52, t, elbowDrift: .17), 10);
      expect(frame.cue, CoachCue.keepElbowsAtSides);
      f.feed((t) => _curl(175, t), 8);
      expect(f.counted, 0);
    });
  });

  group('push-up', () {
    test('counts complete repetitions', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      for (var i = 0; i < 3; i++) {
        f.rep(_pushUp, top: 170, bottom: 80);
      }
      expect(f.tracker.reps, 3);
      expect(f.counted, 3);
    });

    test('does not count a partial repetition and asks to go lower', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.rep(_pushUp, top: 170, bottom: 118);
      expect(f.tracker.reps, 0);
      expect(f.cues, contains(CoachCue.goLower));
    });

    test('sagging hips are flagged and the repetition is discarded', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.feed((t) => _pushUp(170, t), 6);
      f.feed((t) => _pushUp(120, t, hipDrop: 0.08), 2);
      final frame = f.feed((t) => _pushUp(80, t, hipDrop: 0.08), 6);
      expect(frame.assessment, PoseAssessment.needsCorrection);
      expect(frame.cue, CoachCue.keepBackStraight);
      f.feed((t) => _pushUp(170, t), 8);
      expect(f.tracker.reps, 0);

      // A clean repetition afterwards counts again.
      f.rep(_pushUp, top: 170, bottom: 80);
      expect(f.tracker.reps, 1);
    });

    test('piked hips ask to lower the hips', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      final frame = f.feed((t) => _pushUp(170, t, hipDrop: -0.08), 6);
      expect(frame.cue, CoachCue.lowerHips);
    });

    test('losing the pose mid-repetition discards that repetition', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.feed((t) => _pushUp(170, t), 6);
      f.feed((t) => _pushUp(80, t), 6);
      final lost = f.lose(8); // 800 ms > tolerance
      expect(lost.assessment, PoseAssessment.notReadable);
      expect(lost.cue, CoachCue.showFullBody);
      f.feed((t) => _pushUp(170, t), 6);
      expect(f.tracker.reps, 0);
      f.rep(_pushUp, top: 170, bottom: 80);
      expect(f.tracker.reps, 1);
    });

    test('a brief dropout keeps the repetition', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.feed((t) => _pushUp(170, t), 6);
      f.feed((t) => _pushUp(80, t), 6);
      f.lose(3); // 300 ms
      f.feed((t) => _pushUp(170, t), 6);
      expect(f.tracker.reps, 1);
    });

    test('a long gap between results discards an unfinished repetition', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.rep(_pushUp, top: 170, bottom: 80);
      f.feed((t) => _pushUp(170, t), 6);
      f.feed((t) => _pushUp(80, t), 6);
      f.t += ExerciseTracker.lossToleranceMs;
      f.feed((t) => _pushUp(170, t), 6);
      expect(f.tracker.reps, 1);
      f.rep(_pushUp, top: 170, bottom: 80);
      expect(f.tracker.reps, 2);
    });

    test('standing upright is not a push-up position', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      final frame = f.feed(
        (t) => _pose({
          'shoulder': (x: 0.5, y: 0.3),
          'elbow': (x: 0.5, y: 0.45),
          'wrist': (x: 0.5, y: 0.6),
          'hip': (x: 0.5, y: 0.6),
          'ankle': (x: 0.5, y: 0.95),
        }, t),
        5,
      );
      expect(frame.assessment, PoseAssessment.notReadable);
      expect(frame.cue, CoachCue.getIntoPushUpPosition);
    });

    test('nothing is counted while counting is off', () {
      final f = _Feeder(ExerciseTracker(Exercise.pushUp));
      f.feed((t) => _pushUp(170, t), 6, counting: false);
      f.feed((t) => _pushUp(80, t), 6, counting: false);
      f.feed((t) => _pushUp(170, t), 6, counting: false);
      expect(f.tracker.reps, 0);
    });

    test('calibration thresholds change what counts as the bottom', () {
      final tracker = ExerciseTracker(Exercise.pushUp);
      final f = _Feeder(tracker);
      tracker.beginCalibration(CalibrationPosition.extended);
      f.feed((t) => _pushUp(160, t), 8, counting: false);
      expect(tracker.endCalibration(), greaterThanOrEqualTo(5));
      tracker.beginCalibration(CalibrationPosition.bent);
      f.feed((t) => _pushUp(120, t), 20, counting: false);
      expect(tracker.endCalibration(), greaterThanOrEqualTo(5));
      expect(tracker.applyCalibration(), isTrue);
      expect(tracker.flexedThreshold, lessThan(140));
      // 125° would be a partial rep with defaults, but counts when calibrated.
      f.rep(_pushUp, top: 160, bottom: 125);
      expect(tracker.reps, 1);
    });
  });

  group('squat', () {
    test('counts squats from the knee angle', () {
      final f = _Feeder(ExerciseTracker(Exercise.squat));
      f.rep(_squat, top: 175, bottom: 95);
      f.rep(_squat, top: 175, bottom: 95);
      expect(f.tracker.reps, 2);
    });

    test('flags excessive forward lean', () {
      final f = _Feeder(ExerciseTracker(Exercise.squat));
      f.feed((t) => _squat(175, t), 6);
      f.feed((t) => _squat(130, t, torsoLean: 70), 3);
      final frame = f.feed((t) => _squat(95, t, torsoLean: 70), 6);
      expect(frame.cue, CoachCue.keepChestUp);
      f.feed((t) => _squat(175, t), 6);
      expect(f.tracker.reps, 0);
    });

    test('shallow squat asks to squat lower', () {
      final f = _Feeder(ExerciseTracker(Exercise.squat));
      f.rep(_squat, top: 175, bottom: 125);
      expect(f.tracker.reps, 0);
      expect(f.cues, contains(CoachCue.squatLower));
    });
  });

  group('sit-up', () {
    test('counts sit-ups from the hip angle', () {
      final f = _Feeder(ExerciseTracker(Exercise.sitUp));
      f.rep(_sitUp, top: 140, bottom: 60);
      expect(f.tracker.reps, 1);
    });
  });

  group('pull-up', () {
    test('counts pull-ups and flags body swing', () {
      final f = _Feeder(ExerciseTracker(Exercise.pullUp));
      f.rep(_pullUp, top: 170, bottom: 60);
      expect(f.tracker.reps, 1);

      var i = 0;
      final frame = f.feed(
        (t) => _pullUp(170, t, hipX: (i++).isEven ? 0.40 : 0.60),
        8,
      );
      expect(frame.cue, CoachCue.reduceSwing);
    });

    test('counts a shorter pull and a return to bent arms', () {
      final f = _Feeder(ExerciseTracker(Exercise.pullUp));
      BodyPose upperBody(double elbow, int t, {bool hideWrist = false}) =>
          _replaceJoints(_pullUp(elbow, t), {
            BodyLandmark.leftHip: const PosePoint(x: .5, y: .7, visibility: 0),
            BodyLandmark.rightHip: const PosePoint(x: .5, y: .7, visibility: 0),
            if (hideWrist)
              BodyLandmark.leftWrist: const PosePoint(
                x: .5,
                y: .2,
                presence: 0,
              ),
          });

      f.feed((t) => upperBody(145, t), 6);
      f.feed((t) => upperBody(111, t), 6);
      expect(f.tracker.phase, RepPhase.bottom);
      expect(f.tracker.reps, 0);

      f.feed((t) => upperBody(123, t, hideWrist: true), 1);
      f.feed((t) => upperBody(136, t), 12);
      expect(f.tracker.reps, 1);
      expect(f.counted, 1);
    });

    test('gives swing feedback during a counted rep', () {
      final f = _Feeder(ExerciseTracker(Exercise.pullUp));
      f.rep(
        (angle, t) => _pullUp(angle, t, hipX: t % 200 == 0 ? .4 : .6),
        top: 148,
        bottom: 112,
      );

      expect(f.cues, contains(CoachCue.reduceSwing));
      expect(f.tracker.reps, 1);
    });

    test('ignores small elbow movements and cycles broken by pose loss', () {
      final f = _Feeder(ExerciseTracker(Exercise.pullUp));
      f.rep(_pullUp, top: 147, bottom: 134);
      expect(f.tracker.reps, 0);

      f.feed((t) => _pullUp(112, t), 6);
      expect(f.tracker.phase, RepPhase.bottom);
      f.lose(7);
      f.feed((t) => _pullUp(147, t), 8);
      expect(f.tracker.reps, 0);

      f.rep(_pullUp, top: 147, bottom: 112);
      expect(f.tracker.reps, 1);
    });

    test('uses the visible arm when the other wrist is hidden', () {
      final f = _Feeder(ExerciseTracker(Exercise.pullUp));
      f.rep(
        (angle, t) {
          final pose = _pullUp(angle, t);
          return _replaceJoints(pose, {
            BodyLandmark.leftWrist: const PosePoint(
              x: .5,
              y: .2,
              presence: .45,
            ),
            for (final landmark in [
              BodyLandmark.rightShoulder,
              BodyLandmark.rightElbow,
              BodyLandmark.rightWrist,
            ])
              landmark: PosePoint(
                x: pose[landmark].x,
                y: pose[landmark].y,
                visibility: .7,
              ),
          });
        },
        top: 145,
        bottom: 111,
      );

      expect(f.tracker.reps, 1);
    });
  });

  group('plank', () {
    test('accumulates hold time only with valid form while counting', () {
      final f = _Feeder(ExerciseTracker(Exercise.plank));
      f.feed((t) => _plank(t), 10, counting: false);
      expect(f.tracker.holdMilliseconds, 0);

      f.feed((t) => _plank(t), 30);
      final good = f.tracker.holdMilliseconds;
      expect(good, inInclusiveRange(2500, 3000));

      final sag = f.feed((t) => _plank(t, hipDrop: 0.08), 10);
      expect(sag.cue, CoachCue.liftHips);
      expect(sag.holdValid, isFalse);
      final afterSag = f.tracker.holdMilliseconds;
      expect(afterSag - good, lessThanOrEqualTo(400));

      f.lose(5);
      expect(f.tracker.holdMilliseconds, afterSag);
      f.feed((t) => _plank(t), 20);
      expect(f.tracker.holdMilliseconds, greaterThan(afterSag + 1000));
    });

    test('raised hips ask to lower them', () {
      final f = _Feeder(ExerciseTracker(Exercise.plank));
      final frame = f.feed((t) => _plank(t, hipDrop: -0.08), 8);
      expect(frame.cue, CoachCue.lowerHips);
      expect(frame.assessment, PoseAssessment.needsCorrection);
    });
  });

  test('world landmarks give viewpoint-independent joint angles', () {
    // Image shows a foreshortened 90° elbow; world landmarks say 90° too,
    // even though the 2D projection alone would read differently.
    final pose = BodyPose.fromMap(
      {
        BodyLandmark.leftShoulder: const PosePoint(x: 0.5, y: 0.4),
        BodyLandmark.leftElbow: const PosePoint(x: 0.5, y: 0.5),
        BodyLandmark.leftWrist: const PosePoint(x: 0.52, y: 0.5),
      },
      world: {
        BodyLandmark.leftShoulder: const WorldPoint(0, -0.3, 0),
        BodyLandmark.leftElbow: const WorldPoint(0, 0, 0),
        BodyLandmark.leftWrist: const WorldPoint(0, 0, 0.3),
      },
    );
    expect(
      pose.jointAngle(
        BodyLandmark.leftShoulder,
        BodyLandmark.leftElbow,
        BodyLandmark.leftWrist,
      ),
      closeTo(90, 0.01),
    );
  });
}
