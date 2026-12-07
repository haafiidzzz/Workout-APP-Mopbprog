import 'package:camera/camera.dart';
// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pushup/services/pose/pose_estimator.dart';

class WorkoutCameraStub extends CameraPlatform {
  WorkoutCameraStub({
    this.orientation = DeviceOrientation.portraitUp,
    this.preview = const ColoredBox(color: Color(0xFF292F28)),
  });

  final DeviceOrientation orientation;
  final Widget preview;
  DeviceOrientation? lockedOrientation;

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'test camera',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 90,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async => 1;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      Stream.value(DeviceOrientationChangedEvent(orientation));

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => Stream.multi((_) {});

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        CameraInitializedEvent(
          cameraId,
          640,
          480,
          ExposureMode.auto,
          false,
          FocusMode.auto,
          false,
        ),
      );

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {}

  @override
  Future<void> lockCaptureOrientation(
    int cameraId,
    DeviceOrientation orientation,
  ) async {
    lockedOrientation = orientation;
  }

  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) => const Stream.empty();

  @override
  Widget buildPreview(int cameraId) => preview;

  @override
  Future<void> dispose(int cameraId) async {}
}

class WorkoutPoseStub implements PoseEstimator {
  @override
  Stream<PoseSample> get poses => const Stream.empty();

  @override
  void submit(
    CameraImage image, {
    required int rotationDegrees,
    required int timestampMs,
  }) {}

  @override
  Future<void> dispose() async {}
}
