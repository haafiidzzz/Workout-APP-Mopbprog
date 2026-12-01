import 'package:flutter/material.dart';

import '../services/pose/body_pose.dart';
import '../services/pose/camera_geometry.dart';
import '../services/pose/exercise_tracker.dart';

/// Draws the tracked skeleton over a cover-fitted camera preview.
///
/// Landmarks arrive normalized to the upright frame; [mirror] flips them to
/// match a mirrored front-camera preview. Only confidently visible joints are
/// drawn, coloured by the current [assessment].
class PosePainter extends CustomPainter {
  PosePainter({
    required this.poses,
    required this.assessment,
    required this.mirror,
  }) : super(repaint: poses);

  final ValueNotifier<BodyPose?> poses;
  final PoseAssessment assessment;
  final bool mirror;

  static Color colorFor(PoseAssessment assessment) => switch (assessment) {
    PoseAssessment.good => const Color(0xFF4CAF50),
    PoseAssessment.needsCorrection => const Color(0xFFFF5252),
    PoseAssessment.notReadable => const Color(0xFFFFC107),
  };

  static const _majorJoints = {
    BodyLandmark.leftShoulder,
    BodyLandmark.rightShoulder,
    BodyLandmark.leftElbow,
    BodyLandmark.rightElbow,
    BodyLandmark.leftWrist,
    BodyLandmark.rightWrist,
    BodyLandmark.leftHip,
    BodyLandmark.rightHip,
    BodyLandmark.leftKnee,
    BodyLandmark.rightKnee,
    BodyLandmark.leftAnkle,
    BodyLandmark.rightAnkle,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final p = poses.value;
    if (p == null) return;
    final transform = PreviewTransform.fit(
      uprightSize: Size(p.aspectRatio, 1),
      viewSize: size,
      mirror: mirror,
    );
    final color = colorFor(assessment);
    final line = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final halo = Paint()..color = Colors.white;
    final dot = Paint()..color = color;

    final points = [
      for (final joint in BodyLandmark.values)
        p.isVisible(joint) ? transform.map(p[joint].x, p[joint].y) : null,
    ];

    for (final (a, b) in kSkeletonConnections) {
      final start = points[a.index];
      final end = points[b.index];
      if (start != null && end != null) {
        canvas.drawLine(start, end, line);
      }
    }
    for (final joint in BodyLandmark.values) {
      final point = points[joint.index];
      if (point == null) continue;
      final major = _majorJoints.contains(joint);
      canvas.drawCircle(point, major ? 8 : 4, halo);
      canvas.drawCircle(point, major ? 5.5 : 2.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant PosePainter old) =>
      old.poses != poses ||
      old.assessment != assessment ||
      old.mirror != mirror;
}
