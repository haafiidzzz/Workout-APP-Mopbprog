import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class PosePainter extends CustomPainter {
  final Pose? pose;
  final Size imageSize;
  final bool isGoodForm;
  final bool isFrontCamera;

  // Smoothing dilakukan di PoseDetectorService._smoothPose() level, bukan di sini.
  // Menyimpan state di static Map agar persist antar frame (PosePainter di-recreate tiap build).
  // Key = PoseLandmarkType yang benar (bukan approximate dari Y position).
  static final Map<PoseLandmarkType, Offset> _previousPoints = {};
  static const double _smoothingAlpha = 0.5; // 50% old, 50% new (ringan)

  PosePainter({
    required this.pose,
    required this.imageSize,
    required this.isGoodForm,
    this.isFrontCamera = true,
  });

  /// Bersihkan buffer smoothing (panggil saat pose hilang atau session reset)
  static void clearSmoothingBuffer() {
    _previousPoints.clear();
  }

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
          ? Colors.green.withValues(alpha: 0.9)
          : Colors.red.withValues(alpha: 0.9)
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
      canvas, paint, landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.leftElbow], size,
      PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow,
    );
    _drawLine(
      canvas, paint, landmarks[PoseLandmarkType.leftElbow],
      landmarks[PoseLandmarkType.leftWrist], size,
      PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist,
    );
    _drawLine(
      canvas, paint, landmarks[PoseLandmarkType.rightShoulder],
      landmarks[PoseLandmarkType.rightElbow], size,
      PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow,
    );
    _drawLine(
      canvas, paint, landmarks[PoseLandmarkType.rightElbow],
      landmarks[PoseLandmarkType.rightWrist], size,
      PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist,
    );

    // Shoulders
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.rightShoulder], size,
      PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder,
    );

    // Torso
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.leftHip], size,
      PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip,
    );
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.rightShoulder],
      landmarks[PoseLandmarkType.rightHip], size,
      PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip,
    );

    // Hips
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.leftHip],
      landmarks[PoseLandmarkType.rightHip], size,
      PoseLandmarkType.leftHip, PoseLandmarkType.rightHip,
    );

    // Legs
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.leftHip],
      landmarks[PoseLandmarkType.leftKnee], size,
      PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee,
    );
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.leftKnee],
      landmarks[PoseLandmarkType.leftAnkle], size,
      PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle,
    );
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.rightHip],
      landmarks[PoseLandmarkType.rightKnee], size,
      PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee,
    );
    _drawLine(
      canvas, paint,
      landmarks[PoseLandmarkType.rightKnee],
      landmarks[PoseLandmarkType.rightAnkle], size,
      PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle,
    );

    // Draw key joint points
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

    for (final type in keyPoints) {
      final landmark = landmarks[type];
      if (landmark != null) {
        final offset = _getOffset(landmark, size, type);
        canvas.drawCircle(offset, 10, Paint()..color = Colors.white);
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
    if (start == null || end == null) return;
    final startOffset = _getOffset(start, size, startType);
    final endOffset = _getOffset(end, size, endType);
    canvas.drawLine(startOffset, endOffset, paint);
  }

  /// Konversi koordinat landmark ke offset layar.
  /// [type] digunakan sebagai key untuk smoothing buffer — WAJIB eksplisit,
  /// jangan pernah di-approximate dari posisi Y.
  Offset _getOffset(PoseLandmark landmark, Size size, PoseLandmarkType type) {
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    double x = landmark.x * scaleX;
    if (isFrontCamera) {
      x = size.width - x; // Mirror untuk kamera depan
    }

    final rawOffset = Offset(x, landmark.y * scaleY);
    return _smoothPoint(type, rawOffset);
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.isGoodForm != isGoodForm ||
        oldDelegate.isFrontCamera != isFrontCamera;
  }
}
