import 'package:flutter/foundation.dart';

import 'body_pose.dart';
import 'exercise_tracker.dart';
import 'one_euro_filter.dart';

/// Smooths only the screen coordinates. The exercise tracker receives the
/// original landmarks, confidence and world coordinates.
class PoseOverlay extends ValueNotifier<BodyPose?> {
  PoseOverlay() : super(null);

  final _filters = [
    for (final _ in BodyLandmark.values)
      (
        OneEuroFilter(minCutoff: 2, beta: 12, dCutoff: 2.5),
        OneEuroFilter(minCutoff: 2, beta: 12, dCutoff: 2.5),
      ),
  ];

  void update(BodyPose? pose) {
    final previous = value;
    if (previous != null &&
        (pose == null ||
            pose.aspectRatio != previous.aspectRatio ||
            pose.timestampMs - previous.timestampMs >
                ExerciseTracker.maxHoldGapMs)) {
      for (final (x, y) in _filters) {
        x.reset();
        y.reset();
      }
    }
    value = pose == null
        ? null
        : BodyPose(
            landmarks: [
              for (final joint in BodyLandmark.values) _smooth(pose, joint),
            ],
            aspectRatio: pose.aspectRatio,
            timestampMs: pose.timestampMs,
          );
  }

  PosePoint _smooth(BodyPose pose, BodyLandmark joint) {
    final point = pose[joint];
    final (x, y) = _filters[joint.index];
    if (!pose.isVisible(joint)) {
      x.reset();
      y.reset();
      return point;
    }
    return PosePoint(
      x: x.filter(point.x, pose.timestampMs),
      y: y.filter(point.y, pose.timestampMs),
      visibility: point.visibility,
      presence: point.presence,
    );
  }
}
