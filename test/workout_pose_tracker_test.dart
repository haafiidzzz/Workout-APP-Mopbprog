import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:pushup/services/pose_detector_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PoseDetectorService workout tracking', () {
    test('stabilizes sit-up phases with the shared pose tracker', () {
      final tracker = PoseDetectorService();
      final upright = _pose(
        PoseLandmarkType.leftShoulder,
        const Point2(100, 0),
        PoseLandmarkType.leftHip,
        const Point2(100, 100),
        PoseLandmarkType.leftKnee,
        const Point2(100, 200),
      );
      final curled = _pose(
        PoseLandmarkType.leftShoulder,
        const Point2(186, 150),
        PoseLandmarkType.leftHip,
        const Point2(100, 100),
        PoseLandmarkType.leftKnee,
        const Point2(100, 200),
      );

      expect(
        _repeatPose(tracker, upright, 'sitUp', 2),
        PushUpStatus.inProgress,
      );
      expect(_repeatPose(tracker, upright, 'sitUp', 1), PushUpStatus.up);
      expect(_repeatPose(tracker, curled, 'sitUp', 2), PushUpStatus.up);
      expect(_repeatPose(tracker, curled, 'sitUp', 1), PushUpStatus.down);
      expect(_repeatPose(tracker, upright, 'sitUp', 3), PushUpStatus.up);
    });

    test('stabilizes squat phases with the shared pose tracker', () {
      final tracker = PoseDetectorService();
      final standing = _pose(
        PoseLandmarkType.leftHip,
        const Point2(100, 0),
        PoseLandmarkType.leftKnee,
        const Point2(100, 100),
        PoseLandmarkType.leftAnkle,
        const Point2(100, 200),
      );
      final lowered = _pose(
        PoseLandmarkType.leftHip,
        const Point2(186, 150),
        PoseLandmarkType.leftKnee,
        const Point2(100, 100),
        PoseLandmarkType.leftAnkle,
        const Point2(100, 200),
      );

      expect(
        _repeatPose(tracker, standing, 'squat', 2),
        PushUpStatus.inProgress,
      );
      expect(_repeatPose(tracker, standing, 'squat', 1), PushUpStatus.up);
      expect(_repeatPose(tracker, lowered, 'squat', 2), PushUpStatus.up);
      expect(_repeatPose(tracker, lowered, 'squat', 1), PushUpStatus.down);
      expect(_repeatPose(tracker, standing, 'squat', 3), PushUpStatus.up);
    });

    test('requires a stable plank form and resets when pose is lost', () {
      final tracker = PoseDetectorService();
      final plank = _pose(
        PoseLandmarkType.leftShoulder,
        const Point2(0, 100),
        PoseLandmarkType.leftHip,
        const Point2(100, 100),
        PoseLandmarkType.leftAnkle,
        const Point2(200, 100),
      );

      _repeatPose(tracker, plank, 'plank', 3);
      expect(tracker.isWorkoutGoodForm, isTrue);

      tracker.updateWorkoutStatus(null, 'plank');
      expect(tracker.isWorkoutGoodForm, isFalse);
    });
  });
}

PushUpStatus _repeatPose(
  PoseDetectorService tracker,
  Pose pose,
  String exerciseType,
  int frames,
) {
  late PushUpStatus status;
  for (var i = 0; i < frames; i++) {
    status = tracker.updateWorkoutStatus(pose, exerciseType);
  }
  return status;
}

Pose _pose(
  PoseLandmarkType firstType,
  Point2 first,
  PoseLandmarkType middleType,
  Point2 middle,
  PoseLandmarkType lastType,
  Point2 last,
) {
  final landmarks = <PoseLandmarkType, PoseLandmark>{};

  void add(PoseLandmarkType type, Point2 point) {
    landmarks[type] = PoseLandmark(
      type: type,
      x: point.x,
      y: point.y,
      z: 0,
      likelihood: 1,
    );
  }

  add(firstType, first);
  add(middleType, middle);
  add(lastType, last);

  final rightFirst = switch (firstType) {
    PoseLandmarkType.leftShoulder => PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftHip => PoseLandmarkType.rightHip,
    _ => firstType,
  };
  final rightMiddle = switch (middleType) {
    PoseLandmarkType.leftHip => PoseLandmarkType.rightHip,
    PoseLandmarkType.leftKnee => PoseLandmarkType.rightKnee,
    _ => middleType,
  };
  final rightLast = switch (lastType) {
    PoseLandmarkType.leftKnee => PoseLandmarkType.rightKnee,
    PoseLandmarkType.leftAnkle => PoseLandmarkType.rightAnkle,
    _ => lastType,
  };
  if (rightFirst != firstType) add(rightFirst, first);
  if (rightMiddle != middleType) add(rightMiddle, middle);
  if (rightLast != lastType) add(rightLast, last);
  return Pose(landmarks: landmarks);
}

class Point2 {
  const Point2(this.x, this.y);

  final double x;
  final double y;
}
