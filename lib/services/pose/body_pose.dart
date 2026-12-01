import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The 33 BlazePose landmarks, in MediaPipe Pose Landmarker index order.
enum BodyLandmark {
  nose,
  leftEyeInner,
  leftEye,
  leftEyeOuter,
  rightEyeInner,
  rightEye,
  rightEyeOuter,
  leftEar,
  rightEar,
  mouthLeft,
  mouthRight,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftPinky,
  rightPinky,
  leftIndex,
  rightIndex,
  leftThumb,
  rightThumb,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
  leftHeel,
  rightHeel,
  leftFootIndex,
  rightFootIndex,
}

/// Which side of the body faces the camera in a side-view exercise.
enum BodySide { left, right }

/// A landmark in the upright camera frame.
@immutable
class PosePoint {
  const PosePoint({
    required this.x,
    required this.y,
    this.z = 0,
    this.visibility = 1,
    this.presence = 1,
  });

  /// Horizontal position, 0 (left edge) to 1 (right edge) of the upright frame.
  final double x;

  /// Vertical position, 0 (top) to 1 (bottom) of the upright frame.
  final double y;

  /// Relative depth (smaller is closer), scaled like [x].
  final double z;

  /// Model confidence that the landmark is visible (not occluded).
  final double visibility;

  /// Model confidence that the landmark is inside the frame.
  final double presence;
}

/// A landmark in metric 3D space, centred between the hips.
@immutable
class WorldPoint {
  const WorldPoint(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

/// One person's pose for one camera frame, independent of the pose library.
@immutable
class BodyPose {
  const BodyPose({
    required this.landmarks,
    this.world,
    required this.aspectRatio,
    required this.timestampMs,
  }) : assert(landmarks.length == 33);

  /// Builds a pose from a sparse map, filling missing landmarks as invisible.
  /// Mainly useful for tests.
  factory BodyPose.fromMap(
    Map<BodyLandmark, PosePoint> points, {
    Map<BodyLandmark, WorldPoint>? world,
    double aspectRatio = 1,
    int timestampMs = 0,
  }) {
    const hidden = PosePoint(x: 0, y: 0, visibility: 0, presence: 0);
    return BodyPose(
      landmarks: [for (final l in BodyLandmark.values) points[l] ?? hidden],
      world: world == null
          ? null
          : [
              for (final l in BodyLandmark.values)
                world[l] ?? const WorldPoint(0, 0, 0),
            ],
      aspectRatio: aspectRatio,
      timestampMs: timestampMs,
    );
  }

  /// 33 landmarks, normalized to the upright frame.
  final List<PosePoint> landmarks;

  /// 33 metric landmarks when the model provides them.
  final List<WorldPoint>? world;

  /// Width / height of the upright frame, to measure angles in true pixels.
  final double aspectRatio;

  /// Monotonic frame time in milliseconds.
  final int timestampMs;

  PosePoint operator [](BodyLandmark l) => landmarks[l.index];
}

/// Minimum confidence for a landmark to be trusted.
const double kMinLandmarkConfidence = 0.5;

extension BodyPoseGeometry on BodyPose {
  /// Whether [l] is confidently visible and inside the frame.
  bool isVisible(BodyLandmark l) {
    final p = this[l];
    return p.visibility >= kMinLandmarkConfidence &&
        p.presence >= kMinLandmarkConfidence &&
        p.x >= -0.02 &&
        p.x <= 1.02 &&
        p.y >= -0.02 &&
        p.y <= 1.02;
  }

  bool allVisible(Iterable<BodyLandmark> ls) => ls.every(isVisible);

  double meanVisibility(Iterable<BodyLandmark> ls) {
    var sum = 0.0;
    var n = 0;
    for (final l in ls) {
      sum += math.min(this[l].visibility, this[l].presence);
      n++;
    }
    return n == 0 ? 0 : sum / n;
  }

  /// Image point in aspect-corrected units (x scaled by the aspect ratio) so
  /// distances and angles match real pixel geometry.
  ({double x, double y}) _px(BodyLandmark l) =>
      (x: this[l].x * aspectRatio, y: this[l].y);

  /// Angle at [b] formed by [a]-[b]-[c], in degrees (0–180).
  ///
  /// Uses the 3D world landmarks when available, which makes joint angles
  /// independent of how the camera looks at the body; otherwise falls back to
  /// aspect-corrected image coordinates.
  double jointAngle(BodyLandmark a, BodyLandmark b, BodyLandmark c) {
    final w = world;
    if (w != null) {
      final pa = w[a.index], pb = w[b.index], pc = w[c.index];
      final v1 = (pa.x - pb.x, pa.y - pb.y, pa.z - pb.z);
      final v2 = (pc.x - pb.x, pc.y - pb.y, pc.z - pb.z);
      final n1 = math.sqrt(v1.$1 * v1.$1 + v1.$2 * v1.$2 + v1.$3 * v1.$3);
      final n2 = math.sqrt(v2.$1 * v2.$1 + v2.$2 * v2.$2 + v2.$3 * v2.$3);
      if (n1 > 1e-6 && n2 > 1e-6) {
        final cos = (v1.$1 * v2.$1 + v1.$2 * v2.$2 + v1.$3 * v2.$3) / (n1 * n2);
        return math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
      }
    }
    return imageAngle(a, b, c);
  }

  /// Angle at [b] in the 2D upright image, in degrees (0–180).
  double imageAngle(BodyLandmark a, BodyLandmark b, BodyLandmark c) {
    final pa = _px(a), pb = _px(b), pc = _px(c);
    final v1x = pa.x - pb.x, v1y = pa.y - pb.y;
    final v2x = pc.x - pb.x, v2y = pc.y - pb.y;
    final n1 = math.sqrt(v1x * v1x + v1y * v1y);
    final n2 = math.sqrt(v2x * v2x + v2y * v2y);
    if (n1 < 1e-9 || n2 < 1e-9) return 180;
    final cos = (v1x * v2x + v1y * v2y) / (n1 * n2);
    return math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
  }

  /// Angle of the segment [from]→[to] away from horizontal, in degrees
  /// (0 = horizontal, 90 = vertical), measured in the upright image.
  double inclineFromHorizontal(BodyLandmark from, BodyLandmark to) {
    final a = _px(from), b = _px(to);
    final dx = (b.x - a.x).abs(), dy = (b.y - a.y).abs();
    if (dx < 1e-9 && dy < 1e-9) return 0;
    return math.atan2(dy, dx) * 180 / math.pi;
  }

  /// Signed distance of [point] from the line [a]→[c], in aspect-corrected
  /// units and normalized by the line length. Positive means [point] lies
  /// below the line (towards the floor in the upright image).
  double offsetBelowLine(BodyLandmark a, BodyLandmark point, BodyLandmark c) {
    final pa = _px(a), pp = _px(point), pc = _px(c);
    final lx = pc.x - pa.x, ly = pc.y - pa.y;
    final len = math.sqrt(lx * lx + ly * ly);
    if (len < 1e-9) return 0;
    // y of the line at the point's x, compared with the point's y.
    if (lx.abs() < 1e-9) return 0;
    final t = (pp.x - pa.x) / lx;
    final lineY = pa.y + ly * t;
    return (pp.y - lineY) / len;
  }

  /// Distance between two landmarks in aspect-corrected image units.
  double distance(BodyLandmark a, BodyLandmark b) {
    final pa = _px(a), pb = _px(b);
    final dx = pa.x - pb.x, dy = pa.y - pb.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Aspect-corrected horizontal position of a landmark.
  double xOf(BodyLandmark l) => this[l].x * aspectRatio;
}

/// Landmark pairs drawn as the skeleton overlay.
const List<(BodyLandmark, BodyLandmark)> kSkeletonConnections = [
  (BodyLandmark.nose, BodyLandmark.leftEyeInner),
  (BodyLandmark.leftEyeInner, BodyLandmark.leftEye),
  (BodyLandmark.leftEye, BodyLandmark.leftEyeOuter),
  (BodyLandmark.leftEyeOuter, BodyLandmark.leftEar),
  (BodyLandmark.nose, BodyLandmark.rightEyeInner),
  (BodyLandmark.rightEyeInner, BodyLandmark.rightEye),
  (BodyLandmark.rightEye, BodyLandmark.rightEyeOuter),
  (BodyLandmark.rightEyeOuter, BodyLandmark.rightEar),
  (BodyLandmark.mouthLeft, BodyLandmark.mouthRight),
  (BodyLandmark.leftShoulder, BodyLandmark.rightShoulder),
  (BodyLandmark.leftShoulder, BodyLandmark.leftElbow),
  (BodyLandmark.leftElbow, BodyLandmark.leftWrist),
  (BodyLandmark.rightShoulder, BodyLandmark.rightElbow),
  (BodyLandmark.rightElbow, BodyLandmark.rightWrist),
  (BodyLandmark.leftWrist, BodyLandmark.leftPinky),
  (BodyLandmark.leftWrist, BodyLandmark.leftIndex),
  (BodyLandmark.leftWrist, BodyLandmark.leftThumb),
  (BodyLandmark.leftPinky, BodyLandmark.leftIndex),
  (BodyLandmark.rightWrist, BodyLandmark.rightPinky),
  (BodyLandmark.rightWrist, BodyLandmark.rightIndex),
  (BodyLandmark.rightWrist, BodyLandmark.rightThumb),
  (BodyLandmark.rightPinky, BodyLandmark.rightIndex),
  (BodyLandmark.leftShoulder, BodyLandmark.leftHip),
  (BodyLandmark.rightShoulder, BodyLandmark.rightHip),
  (BodyLandmark.leftHip, BodyLandmark.rightHip),
  (BodyLandmark.leftHip, BodyLandmark.leftKnee),
  (BodyLandmark.leftKnee, BodyLandmark.leftAnkle),
  (BodyLandmark.rightHip, BodyLandmark.rightKnee),
  (BodyLandmark.rightKnee, BodyLandmark.rightAnkle),
  (BodyLandmark.leftAnkle, BodyLandmark.leftHeel),
  (BodyLandmark.leftHeel, BodyLandmark.leftFootIndex),
  (BodyLandmark.leftAnkle, BodyLandmark.leftFootIndex),
  (BodyLandmark.rightAnkle, BodyLandmark.rightHeel),
  (BodyLandmark.rightHeel, BodyLandmark.rightFootIndex),
  (BodyLandmark.rightAnkle, BodyLandmark.rightFootIndex),
];
