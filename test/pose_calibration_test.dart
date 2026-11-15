import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/pose_detector_service.dart';

void main() {
  group('PoseDetectorService.calibrationThresholds', () {
    test('derives separate thresholds from captured positions', () {
      final thresholds = PoseDetectorService.calibrationThresholds(
        extendedAngle: 170,
        bentAngle: 90,
      );

      expect(thresholds, isNotNull);
      expect(thresholds!.bent, closeTo(118, 0.001));
      expect(thresholds.extended, closeTo(150, 0.001));
    });

    test('supports sit-up and squat ranges captured from body joints', () {
      final sitUp = PoseDetectorService.calibrationThresholds(
        extendedAngle: 168,
        bentAngle: 82,
      );
      final squat = PoseDetectorService.calibrationThresholds(
        extendedAngle: 176,
        bentAngle: 92,
      );

      expect(sitUp, isNotNull);
      expect(sitUp!.bent, closeTo(112.1, 0.001));
      expect(sitUp.extended, closeTo(146.5, 0.001));
      expect(squat, isNotNull);
      expect(squat!.bent, closeTo(121.4, 0.001));
      expect(squat.extended, closeTo(155, 0.001));
    });

    test('rejects a range too small to calibrate reliably', () {
      expect(
        PoseDetectorService.calibrationThresholds(
          extendedAngle: 150,
          bentAngle: 130,
        ),
        isNull,
      );
    });

    test('rejects reversed or out-of-range angles', () {
      expect(
        PoseDetectorService.calibrationThresholds(
          extendedAngle: 80,
          bentAngle: 150,
        ),
        isNull,
      );
      expect(
        PoseDetectorService.calibrationThresholds(
          extendedAngle: 181,
          bentAngle: 80,
        ),
        isNull,
      );
    });
  });
}
