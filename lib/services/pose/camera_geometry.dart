// Camera geometry and frame conversion for MediaPipe pose tracking.
//
// Rotation, mirroring and cover-fit rules are adapted from Google's
// flutter-mediapipe gallery (gallery/lib/live/camera_geometry.dart and
// camera_frame.dart, Apache-2.0), which were validated on real Android and
// iOS devices.

import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;

/// Clockwise rotation, in degrees, that stands a delivered camera frame
/// upright for the current device orientation. Passed straight to MediaPipe
/// as `rotationDegrees`.
int uprightRotationDegrees({
  required int width,
  required int height,
  required int sensorOrientation,
  required bool isFrontCamera,
  required DeviceOrientation deviceOrientation,
  TargetPlatform? platform,
}) {
  final target = platform ?? defaultTargetPlatform;
  if (target == TargetPlatform.iOS) {
    final portrait =
        deviceOrientation == DeviceOrientation.portraitUp ||
        deviceOrientation == DeviceOrientation.portraitDown;
    if (!portrait || height >= width) return 0;
    return sensorOrientation == 90 || sensorOrientation == 270
        ? sensorOrientation
        : 0;
  }
  if (target == TargetPlatform.android) {
    final deviceRotation = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final total = isFrontCamera
        ? (sensorOrientation + deviceRotation) % 360
        : (sensorOrientation - deviceRotation + 360) % 360;
    return total == 90 || total == 180 || total == 270 ? total : 0;
  }
  return 0;
}

/// Whether the preview is mirrored while the frames handed to the task are
/// not (Android front camera), so the overlay must be flipped to match.
bool previewIsMirrored({
  required bool isFrontCamera,
  TargetPlatform? platform,
}) {
  final target = platform ?? defaultTargetPlatform;
  return (target == TargetPlatform.android && isFrontCamera) ||
      target == TargetPlatform.windows;
}

/// Aspect ratio of the box the preview occupies. `CameraController`'s ratio
/// describes the landscape sensor; `CameraPreview` inverts it in portrait.
double previewAspectRatio(
  double cameraAspectRatio,
  DeviceOrientation deviceOrientation,
) {
  final portrait =
      deviceOrientation == DeviceOrientation.portraitUp ||
      deviceOrientation == DeviceOrientation.portraitDown;
  if (cameraAspectRatio == 0) return 1;
  return portrait ? 1 / cameraAspectRatio : cameraAspectRatio;
}

/// Maps normalized upright-frame points onto a cover-fitted preview box.
class PreviewTransform {
  const PreviewTransform({
    required this.mirror,
    required this.uprightSize,
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  /// Cover-fits an [uprightSize] frame into a [viewSize] box.
  factory PreviewTransform.fit({
    required Size uprightSize,
    required Size viewSize,
    required bool mirror,
  }) {
    final double scale;
    var offsetX = 0.0;
    var offsetY = 0.0;
    if (uprightSize.isEmpty || viewSize.isEmpty) {
      scale = 1;
    } else if (uprightSize.width / uprightSize.height >
        viewSize.width / viewSize.height) {
      scale = viewSize.height / uprightSize.height;
      offsetX = (viewSize.width - uprightSize.width * scale) / 2;
    } else {
      scale = viewSize.width / uprightSize.width;
      offsetY = (viewSize.height - uprightSize.height * scale) / 2;
    }
    return PreviewTransform(
      mirror: mirror,
      uprightSize: uprightSize,
      scale: scale,
      offsetX: offsetX,
      offsetY: offsetY,
    );
  }

  final bool mirror;
  final Size uprightSize;
  final double scale;
  final double offsetX;
  final double offsetY;

  Offset map(double x, double y) => Offset(
    (mirror ? 1 - x : x) * uprightSize.width * scale + offsetX,
    y * uprightSize.height * scale + offsetY,
  );
}

/// An RGB image already stood upright.
typedef UprightRgb = ({Uint8List pixels, int width, int height});

/// Writes pixel (ox, oy) of an [outW]×[outH] grid at its position after
/// [quarterTurns] clockwise quarter turns. Returns the destination pixel
/// index for the start of row [oy] and the index step between columns.
({int base, int step, int width, int height}) _rotationLayout(
  int outW,
  int outH,
  int oy,
  int quarterTurns,
) {
  final k = quarterTurns % 4;
  final uw = k.isOdd ? outH : outW;
  final uh = k.isOdd ? outW : outH;
  return switch (k) {
    1 => (base: outH - 1 - oy, step: uw, width: uw, height: uh),
    2 => (
      base: (outH - 1 - oy) * uw + outW - 1,
      step: -1,
      width: uw,
      height: uh,
    ),
    3 => (base: (outW - 1) * uw + oy, step: -uw, width: uw, height: uh),
    _ => (base: oy * uw, step: 1, width: uw, height: uh),
  };
}

int _clamp255(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);

/// Converts Android YUV_420_888 planes (planar or semi-planar, row-padded)
/// into packed RGB and stands it upright in the same pass by writing each
/// pixel straight to its rotated position ([quarterTurns] clockwise).
/// With [step] 2 the image is subsampled to half size.
///
/// Rotating here, instead of asking MediaPipe to rotate, was verified on a
/// device: the runtime's `rotationDegrees` option returned inconsistent
/// landmarks, while upright input gives correct ones.
UprightRgb yuv420ToRgb({
  required int width,
  required int height,
  required Uint8List y,
  required Uint8List u,
  required Uint8List v,
  required int yRowStride,
  required int uvRowStride,
  int yPixelStride = 1,
  int uvPixelStride = 1,
  int step = 1,
  int quarterTurns = 0,
}) {
  final outW = width ~/ step;
  final outH = height ~/ step;
  final rgb = Uint8List(outW * outH * 3);
  var uw = outW, uh = outH;
  for (var oy = 0; oy < outH; oy++) {
    final layout = _rotationLayout(outW, outH, oy, quarterTurns);
    uw = layout.width;
    uh = layout.height;
    var p = layout.base;
    final rowStep = layout.step;
    final row = oy * step;
    final yRow = row * yRowStride;
    final uvRow = (row >> 1) * uvRowStride;
    for (var ox = 0; ox < outW; ox++) {
      final col = ox * step;
      final c = y[yRow + col * yPixelStride] - 16;
      final uvIndex = uvRow + (col >> 1) * uvPixelStride;
      final d = u[uvIndex] - 128;
      final e = v[uvIndex] - 128;
      final c298 = 298 * (c < 0 ? 0 : c);
      final i = p * 3;
      rgb[i] = _clamp255((c298 + 409 * e + 128) >> 8);
      rgb[i + 1] = _clamp255((c298 - 100 * d - 208 * e + 128) >> 8);
      rgb[i + 2] = _clamp255((c298 + 516 * d + 128) >> 8);
      p += rowStep;
    }
  }
  return (pixels: rgb, width: uw, height: uh);
}

/// Converts a single-plane NV21 buffer (Y plane then interleaved V/U) into
/// upright RGB, like [yuv420ToRgb].
UprightRgb nv21ToRgb({
  required int width,
  required int height,
  required Uint8List bytes,
  required int rowStride,
  int step = 1,
  int quarterTurns = 0,
}) {
  final uvStart = rowStride * height;
  final outW = width ~/ step;
  final outH = height ~/ step;
  final rgb = Uint8List(outW * outH * 3);
  var uw = outW, uh = outH;
  for (var oy = 0; oy < outH; oy++) {
    final layout = _rotationLayout(outW, outH, oy, quarterTurns);
    uw = layout.width;
    uh = layout.height;
    var p = layout.base;
    final rowStep = layout.step;
    final row = oy * step;
    final yRow = row * rowStride;
    final uvRow = uvStart + (row >> 1) * rowStride;
    for (var ox = 0; ox < outW; ox++) {
      final col = ox * step;
      final c = bytes[yRow + col] - 16;
      final uvIndex = uvRow + (col & ~1);
      final e = bytes[uvIndex] - 128; // V
      final d = bytes[uvIndex + 1] - 128; // U
      final c298 = 298 * (c < 0 ? 0 : c);
      final i = p * 3;
      rgb[i] = _clamp255((c298 + 409 * e + 128) >> 8);
      rgb[i + 1] = _clamp255((c298 - 100 * d - 208 * e + 128) >> 8);
      rgb[i + 2] = _clamp255((c298 + 516 * d + 128) >> 8);
      p += rowStep;
    }
  }
  return (pixels: rgb, width: uw, height: uh);
}

/// Converts 4-byte pixels (BGRA, or RGBA when [isRgba]) into upright RGB.
UprightRgb packed4ToRgb({
  required int width,
  required int height,
  required Uint8List bytes,
  required int rowStride,
  bool isRgba = false,
  int quarterTurns = 0,
}) {
  final rgb = Uint8List(width * height * 3);
  var uw = width, uh = height;
  final ri = isRgba ? 0 : 2, bi = isRgba ? 2 : 0;
  for (var oy = 0; oy < height; oy++) {
    final layout = _rotationLayout(width, height, oy, quarterTurns);
    uw = layout.width;
    uh = layout.height;
    var p = layout.base;
    final rowStep = layout.step;
    var src = oy * rowStride;
    for (var ox = 0; ox < width; ox++) {
      final i = p * 3;
      rgb[i] = bytes[src + ri];
      rgb[i + 1] = bytes[src + 1];
      rgb[i + 2] = bytes[src + bi];
      src += 4;
      p += rowStep;
    }
  }
  return (pixels: rgb, width: uw, height: uh);
}
