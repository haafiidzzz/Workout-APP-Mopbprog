import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/pose/camera_geometry.dart';
import 'package:pushup/utils/uuid.dart';

void main() {
  group('uprightRotationDegrees on Android', () {
    int rotation({
      required int sensor,
      required bool front,
      required DeviceOrientation device,
    }) => uprightRotationDegrees(
      width: 640,
      height: 480,
      sensorOrientation: sensor,
      isFrontCamera: front,
      deviceOrientation: device,
      platform: TargetPlatform.android,
    );

    test('portrait phone, back camera (sensor 90)', () {
      expect(
        rotation(
          sensor: 90,
          front: false,
          device: DeviceOrientation.portraitUp,
        ),
        90,
      );
    });

    test('portrait phone, front camera (sensor 270)', () {
      expect(
        rotation(
          sensor: 270,
          front: true,
          device: DeviceOrientation.portraitUp,
        ),
        270,
      );
    });

    test('landscape-left phone, front camera (sensor 270)', () {
      expect(
        rotation(
          sensor: 270,
          front: true,
          device: DeviceOrientation.landscapeLeft,
        ),
        0,
      );
    });

    test('landscape-right phone, back camera (sensor 90)', () {
      expect(
        rotation(
          sensor: 90,
          front: false,
          device: DeviceOrientation.landscapeRight,
        ),
        180,
      );
    });
  });

  test('front preview is mirrored on Android only', () {
    expect(
      previewIsMirrored(isFrontCamera: true, platform: TargetPlatform.android),
      isTrue,
    );
    expect(
      previewIsMirrored(isFrontCamera: false, platform: TargetPlatform.android),
      isFalse,
    );
    expect(
      previewIsMirrored(isFrontCamera: true, platform: TargetPlatform.iOS),
      isFalse,
    );
  });

  test('PreviewTransform cover-fits and mirrors', () {
    final t = PreviewTransform.fit(
      uprightSize: const Size(4, 3),
      viewSize: const Size(400, 300),
      mirror: true,
    );
    expect(t.map(0, 0), const Offset(400, 0));
    expect(t.map(1, 1), const Offset(0, 300));
  });

  group('YUV conversion', () {
    test('converts planar YUV420 grey and colour pixels', () {
      // 2x2 image: Y = 235 (white) everywhere, neutral chroma.
      final rgb = yuv420ToRgb(
        width: 2,
        height: 2,
        y: Uint8List.fromList([235, 235, 235, 235]),
        u: Uint8List.fromList([128]),
        v: Uint8List.fromList([128]),
        yRowStride: 2,
        uvRowStride: 1,
      );
      expect(rgb.pixels.length, 12);
      expect(rgb.pixels.every((c) => c == 255), isTrue);

      // Strong red chroma.
      final red = yuv420ToRgb(
        width: 2,
        height: 2,
        y: Uint8List.fromList([81, 81, 81, 81]),
        u: Uint8List.fromList([90]),
        v: Uint8List.fromList([240]),
        yRowStride: 2,
        uvRowStride: 1,
      );
      expect(red.pixels[0], greaterThan(200));
      expect(red.pixels[1], lessThan(60));
      expect(red.pixels[2], lessThan(60));
    });

    test('handles row padding and subsampling', () {
      final rgb = yuv420ToRgb(
        width: 4,
        height: 2,
        y: Uint8List.fromList([16, 0, 16, 0, 0, 0, 0, 0, 16, 16, 16, 16]),
        u: Uint8List.fromList([128, 128, 0]),
        v: Uint8List.fromList([128, 128, 0]),
        yRowStride: 6,
        uvRowStride: 3,
        step: 2,
      );
      expect(rgb.pixels.length, 2 * 1 * 3);
      expect(rgb.pixels.every((c) => c == 0), isTrue);
    });

    test('converts NV21', () {
      final rgb = nv21ToRgb(
        width: 2,
        height: 2,
        bytes: Uint8List.fromList([235, 235, 235, 235, 128, 128]),
        rowStride: 2,
      );
      expect(rgb.pixels.every((c) => c == 255), isTrue);
    });

    // 3x2 grey ramp: luma encodes each pixel's position so rotation can be
    // checked exactly. Chroma is neutral, so R = G = B.
    List<int> rotatedLuma(int turns) {
      final y = Uint8List.fromList([16, 50, 84, 118, 152, 186]);
      final out = yuv420ToRgb(
        width: 3,
        height: 2,
        y: y,
        u: Uint8List.fromList([128, 128]),
        v: Uint8List.fromList([128, 128]),
        yRowStride: 3,
        uvRowStride: 2,
        quarterTurns: turns,
      );
      expect(out.width, turns.isOdd ? 2 : 3);
      expect(out.height, turns.isOdd ? 3 : 2);
      return [for (var i = 0; i < out.pixels.length; i += 3) out.pixels[i]];
    }

    test('stands frames upright while converting', () {
      // Source (luma rank):   0 1 2
      //                       3 4 5
      final r0 = rotatedLuma(0);
      int rank(int v) => r0.indexOf(v);
      List<int> ranks(List<int> values) => [for (final v in values) rank(v)];

      expect(ranks(r0), [0, 1, 2, 3, 4, 5]);
      // 90° clockwise:  3 0 / 4 1 / 5 2
      expect(ranks(rotatedLuma(1)), [3, 0, 4, 1, 5, 2]);
      // 180°:           5 4 3 / 2 1 0
      expect(ranks(rotatedLuma(2)), [5, 4, 3, 2, 1, 0]);
      // 270° clockwise: 2 5 / 1 4 / 0 3
      expect(ranks(rotatedLuma(3)), [2, 5, 1, 4, 0, 3]);
    });

    test('packed BGRA converts channels and rotates', () {
      // 2x1 image: blue pixel then red pixel (BGRA order).
      final out = packed4ToRgb(
        width: 2,
        height: 1,
        bytes: Uint8List.fromList([255, 0, 0, 255, 0, 0, 255, 255]),
        rowStride: 8,
        quarterTurns: 1,
      );
      expect(out.width, 1);
      expect(out.height, 2);
      expect(out.pixels, [0, 0, 255, 255, 0, 0]);
    });
  });

  test('uuidV4 produces valid, unique ids', () {
    final ids = {for (var i = 0; i < 100; i++) uuidV4()};
    expect(ids.length, 100);
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(ids.every(pattern.hasMatch), isTrue);
  });
}
