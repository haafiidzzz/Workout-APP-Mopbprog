// On-device check of the real MediaPipe pipeline:
//   flutter test integration_test/pose_estimator_test.dart -d <device>
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:pushup/services/pose/body_pose.dart';
import 'package:pushup/services/pose/pose_estimator.dart';

import 'person_image.dart';

Future<(Uint8List, int, int)> _decode() async {
  final codec = await ui.instantiateImageCodec(base64Decode(kPersonJpegBase64));
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (data!.buffer.asUint8List(), image.width, image.height);
}

/// Encodes the upright photo as a YUV420 frame in sensor layout (rotated 90°
/// counter-clockwise), the way a phone camera delivers it.
({Uint8List y, Uint8List u, Uint8List v, int width, int height}) _sensorYuv(
  Uint8List rgba,
  int w,
  int h,
) {
  final sw = h, sh = w; // sensor frame is the photo turned on its side
  final y = Uint8List(sw * sh);
  final u = Uint8List(((sw + 1) ~/ 2) * ((sh + 1) ~/ 2));
  final v = Uint8List(u.length);
  for (var sy = 0; sy < sh; sy++) {
    for (var sx = 0; sx < sw; sx++) {
      // Sensor (sx, sy) shows upright pixel (ux, uy) = (w - 1 - sy, sx).
      final i = (sx * w + (w - 1 - sy)) * 4;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      y[sy * sw + sx] = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
      if (sx.isEven && sy.isEven) {
        final c = (sy ~/ 2) * ((sw + 1) ~/ 2) + sx ~/ 2;
        u[c] = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
        v[c] = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;
      }
    }
  }
  return (y: y, u: u, v: v, width: sw, height: sh);
}

Future<BodyPose?> _detect(
  MediaPipePoseEstimator estimator,
  void Function(int timestampMs) submit,
) async {
  BodyPose? pose;
  // Live-stream mode tracks across frames; feed a few to let it settle.
  for (var i = 0; i < 3; i++) {
    final timestampMs = i * 33;
    final next = estimator.poses.first;
    submit(timestampMs);
    final result = await next.timeout(const Duration(seconds: 30));
    expect(result.timestampMs, timestampMs);
    pose = result.pose;
  }
  return pose;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('MediaPipe finds the pose, its angles, and upright frames', (
    tester,
  ) async {
    final (rgba, w, h) = (await tester.runAsync(_decode))!;

    final estimator = (await tester.runAsync(MediaPipePoseEstimator.create))!;
    final original = VisionImage.fromPixels(
      pixels: rgba,
      width: w,
      height: h,
      format: VisionPixelFormat.rgba,
    );
    final upright = (await tester.runAsync(
      () => _detect(
        estimator,
        (timestamp) =>
            estimator.submitUpright(original, timestampMs: timestamp),
      ),
    ))!;
    await tester.runAsync(estimator.dispose);

    for (final l in [
      BodyLandmark.leftShoulder,
      BodyLandmark.rightShoulder,
      BodyLandmark.leftElbow,
      BodyLandmark.rightElbow,
      BodyLandmark.leftHip,
      BodyLandmark.rightHip,
      BodyLandmark.leftKnee,
      BodyLandmark.rightKnee,
    ]) {
      expect(upright.isVisible(l), isTrue, reason: '$l should be visible');
    }
    expect(upright.world, isNotNull);
    expect(upright.aspectRatio, closeTo(w / h, 0.01));

    final elbows = [
      upright.jointAngle(
        BodyLandmark.leftShoulder,
        BodyLandmark.leftElbow,
        BodyLandmark.leftWrist,
      ),
      upright.jointAngle(
        BodyLandmark.rightShoulder,
        BodyLandmark.rightElbow,
        BodyLandmark.rightWrist,
      ),
    ];
    final knees = [
      upright.jointAngle(
        BodyLandmark.leftHip,
        BodyLandmark.leftKnee,
        BodyLandmark.leftAnkle,
      ),
      upright.jointAngle(
        BodyLandmark.rightHip,
        BodyLandmark.rightKnee,
        BodyLandmark.rightAnkle,
      ),
    ];
    debugPrint(
      'POSE elbows ${elbows.map((a) => a.toStringAsFixed(1)).toList()} '
      'knees ${knees.map((a) => a.toStringAsFixed(1)).toList()}',
    );
    // In the photo both arms are held straight and the front knee is bent.
    expect(elbows.every((a) => a > 150), isTrue);
    expect(knees.reduce((a, b) => a < b ? a : b), lessThan(130));
    expect(
      upright[BodyLandmark.leftShoulder].y,
      lessThan(upright[BodyLandmark.leftHip].y),
    );
    expect(
      upright[BodyLandmark.leftHip].y,
      lessThan(upright[BodyLandmark.leftAnkle].y),
    );

    // Camera path: sideways YUV sensor frame -> upright RGB -> MediaPipe.
    final yuv = _sensorYuv(rgba, w, h);
    final sensorImage = CameraImage.fromPlatformInterface(
      CameraImageData(
        width: yuv.width,
        height: yuv.height,
        format: const CameraImageFormat(ImageFormatGroup.yuv420, raw: 35),
        planes: [
          CameraImagePlane(
            bytes: yuv.y,
            bytesPerRow: yuv.width,
            bytesPerPixel: 1,
          ),
          for (final bytes in [yuv.u, yuv.v])
            CameraImagePlane(
              bytes: bytes,
              bytesPerRow: (yuv.width + 1) ~/ 2,
              bytesPerPixel: 1,
            ),
        ],
      ),
    );
    final fresh = (await tester.runAsync(MediaPipePoseEstimator.create))!;
    final fromCamera = (await tester.runAsync(
      () => _detect(
        fresh,
        (timestamp) => fresh.submit(
          sensorImage,
          rotationDegrees: 90,
          timestampMs: timestamp,
        ),
      ),
    ))!;
    await tester.runAsync(fresh.dispose);
    expect(fromCamera.aspectRatio, closeTo(w / h, 0.01));

    var maxError = 0.0;
    for (final l in [
      BodyLandmark.nose,
      BodyLandmark.leftShoulder,
      BodyLandmark.rightShoulder,
      BodyLandmark.leftHip,
      BodyLandmark.rightHip,
      BodyLandmark.leftKnee,
      BodyLandmark.rightKnee,
      BodyLandmark.leftAnkle,
      BodyLandmark.rightAnkle,
    ]) {
      final dx = (fromCamera[l].x - upright[l].x).abs();
      final dy = (fromCamera[l].y - upright[l].y).abs();
      maxError = [maxError, dx, dy].reduce((a, b) => a > b ? a : b);
    }
    debugPrint(
      'POSE camera-path max landmark error ${maxError.toStringAsFixed(4)}',
    );
    expect(maxError, lessThan(0.03));
  });
}
