import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class PosePainter extends CustomPainter {
  final Pose? pose;
  final Size imageSize;
  final bool isGoodForm;
  final bool isFrontCamera;

  // FIX #5: Ganti dari `static` ke instance field agar tidak cross-contaminate antar frame
  final Map<PoseLandmarkType, Offset> _previousPoints = {};
  static const double _smoothingAlpha = 0.6; // 60% old, 40% new

  PosePainter({
    required this.pose,
    required this.imageSize,
    required this.isGoodForm,
    this.isFrontCamera = true,
  });

  // SMOOTHING FUNCTION - Low-pass filter untuk joint
  Offset _smoothPoint(PoseLandmarkType type, Offset current) {
    if (!_previousPoints.containsKey(type)) {
      _previousPoints[type] = current;
      return current;
    }

    final old = _previousPoints[type]!;
    final smoothed = Offset(
      old.dx * _smoothingAlpha + current.dx * (1 - _smoothingAlpha),
      old.dy * _smoothingAlpha + current.dy * (1 - _smoothingAlpha),
    );
    _previousPoints[type] = smoothed;
    return smoothed;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (pose == null) return;

    final paint = Paint()
      ..color = isGoodForm
          ? Colors.green.withOpacity(0.9)
          : Colors.red.withOpacity(0.9)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final pointPaint = Paint()
      ..color = isGoodForm ? Colors.green : Colors.red
      ..style = PaintingStyle.fill;

    final landmarks = pose!.landmarks;

    // Draw body connections
    // Arms
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.leftElbow],
      size,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftElbow],
      landmarks[PoseLandmarkType.leftWrist],
      size,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.rightShoulder],
      landmarks[PoseLandmarkType.rightElbow],
      size,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.rightElbow],
      landmarks[PoseLandmarkType.rightWrist],
      size,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );

    // Shoulders
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.rightShoulder],
      size,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
    );

    // Torso
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.leftHip],
      size,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.rightShoulder],
      landmarks[PoseLandmarkType.rightHip],
      size,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
    );

    // Hips
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftHip],
      landmarks[PoseLandmarkType.rightHip],
      size,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
    );

    // Legs
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftHip],
      landmarks[PoseLandmarkType.leftKnee],
      size,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.leftKnee],
      landmarks[PoseLandmarkType.leftAnkle],
      size,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.rightHip],
      landmarks[PoseLandmarkType.rightKnee],
      size,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
    );
    _drawLine(
      canvas,
      paint,
      landmarks[PoseLandmarkType.rightKnee],
      landmarks[PoseLandmarkType.rightAnkle],
      size,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
    );

    // Draw key points only (not all landmarks)
    final keyPoints = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    for (var type in keyPoints) {
      final landmark = landmarks[type];
      if (landmark != null) {
        // FIX #4: Pass type langsung ke _getOffset, bukan di-approximate dari Y position
        final offset = _getOffset(landmark, size, type);
        // Draw white circle as border
        canvas.drawCircle(
          offset,
          10,
          Paint()..color = Colors.white,
        );
        // Draw colored center
        canvas.drawCircle(offset, 7, pointPaint);
      }
    }
  }

  void _drawLine(
    Canvas canvas,
    Paint paint,
    PoseLandmark? start,
    PoseLandmark? end,
    Size size,
    PoseLandmarkType startType,
    PoseLandmarkType endType,
  ) {
    if (start != null && end != null) {
      // FIX #4: Pass type eksplisit ke _getOffset
      final startOffset = _getOffset(start, size, startType);
      final endOffset = _getOffset(end, size, endType);

      canvas.drawLine(startOffset, endOffset, paint);
    }
  }

  // FIX #4: Tambahkan parameter `type` agar smoothing key selalu tepat
  Offset _getOffset(PoseLandmark landmark, Size size, PoseLandmarkType type) {
    // Scale coordinates properly
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    // Mirror X coordinate for front camera
    double x = landmark.x * scaleX;
    if (isFrontCamera) {
      x = size.width - x;
    }

    final rawOffset = Offset(x, landmark.y * scaleY);

    // FIX #4 & #5: Gunakan type yang benar dan instance map (bukan static)
    return _smoothPoint(type, rawOffset);
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.isGoodForm != isGoodForm ||
        oldDelegate.isFrontCamera != isFrontCamera;
  }
}
