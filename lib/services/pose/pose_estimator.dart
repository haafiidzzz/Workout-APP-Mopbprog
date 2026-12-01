import 'dart:async';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'body_pose.dart';
import 'camera_geometry.dart';

/// A result and the original frame's time, even when no person was found.
typedef PoseSample = ({BodyPose? pose, int timestampMs});

/// Turns camera frames into [BodyPose]s. Implemented by
/// [MediaPipePoseEstimator]; tests can provide their own.
abstract class PoseEstimator {
  /// One event per processed frame: a pose, or `null` when nobody is found.
  /// Errors from the runtime are delivered as stream errors.
  Stream<PoseSample> get poses;

  /// Submits a frame. Returns immediately; a frame is dropped if the model
  /// is still busy with an older one, so the app never falls behind.
  void submit(
    CameraImage image, {
    required int rotationDegrees,
    required int timestampMs,
  });

  Future<void> dispose();
}

/// Google's MediaPipe Pose Landmarker (BlazePose GHUM, "full" model) running
/// on device in live-stream mode, with 33 landmarks plus 3D world landmarks.
class MediaPipePoseEstimator implements PoseEstimator {
  MediaPipePoseEstimator._(this._task) {
    _subscription = _task.results.listen(
      _onResult,
      onError: _controller.addError,
      onDone: _controller.close,
    );
  }

  /// Model bundled in `assets/models/`, Google's float16 "full" variant: the
  /// best accuracy/latency balance for real-time fitness tracking on phones.
  static const modelAsset = 'assets/models/pose_landmarker_full.task';

  static Future<MediaPipePoseEstimator> create() async {
    final data = await rootBundle.load(modelAsset);
    final task = await PoseLandmarker.create(
      PoseLandmarkerOptions(
        modelBytes: data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
        runningMode: RunningMode.liveStream,
        numPoses: 1,
        minPoseDetectionConfidence: 0.5,
        minPosePresenceConfidence: 0.5,
        minTrackingConfidence: 0.5,
      ),
    );
    return MediaPipePoseEstimator._(task);
  }

  final PoseLandmarker _task;
  final _controller = StreamController<PoseSample>.broadcast();
  late final StreamSubscription<PoseLandmarkerResult> _subscription;
  final _clock = Stopwatch()..start();
  Future<_CameraFrameConverter>? _converter;
  var _lastTimestamp = -1;
  var _disposed = false;

  @override
  Stream<PoseSample> get poses => _controller.stream;

  /// Frames MediaPipe skipped because a newer one replaced them.
  int get droppedFrames => _task.droppedFrames;

  @override
  void submit(
    CameraImage image, {
    required int rotationDegrees,
    required int timestampMs,
  }) {
    // Conversion (and rotation to upright) runs only if MediaPipe actually
    // processes this frame.
    submitUpright(
      VisionImage.deferred(() async {
        if (kIsWeb) {
          return visionImageFromCamera(image, rotationDegrees: rotationDegrees);
        }
        final converter = await (_converter ??= _CameraFrameConverter.start());
        return converter.convert(image, rotationDegrees);
      }),
      timestampMs: timestampMs,
    );
  }

  /// Submits an image that is already upright. MediaPipe is never asked to
  /// rotate: on-device tests showed its rotation option returns inconsistent
  /// landmarks, while upright input is reliable.
  void submitUpright(VisionImage image, {int? timestampMs}) {
    if (_disposed) return;
    final now = timestampMs ?? _clock.elapsedMilliseconds;
    _lastTimestamp = now > _lastTimestamp ? now : _lastTimestamp + 1;
    _task.detectAsync(image, timestampMilliseconds: _lastTimestamp);
  }

  void _onResult(PoseLandmarkerResult result) {
    final timestamp = result.timestampMilliseconds;
    if (_disposed || timestamp == null) return;
    final image = result.poseLandmarks.isEmpty
        ? null
        : result.poseLandmarks.first;
    if (image == null || image.length < 33) {
      _controller.add((pose: null, timestampMs: timestamp));
      return;
    }
    final aspect = result.imageWidth / result.imageHeight;
    final world = result.poseWorldLandmarks.isEmpty
        ? null
        : result.poseWorldLandmarks.first;

    _controller.add((
      timestampMs: timestamp,
      pose: BodyPose(
        landmarks: [
          for (final l in image.take(33))
            PosePoint(
              x: l.x,
              y: l.y,
              z: l.z,
              visibility: l.visibility ?? 1,
              presence: l.presence ?? 1,
            ),
        ],
        world: world == null || world.length < 33
            ? null
            : [for (final l in world.take(33)) WorldPoint(l.x, l.y, l.z)],
        aspectRatio: aspect.isFinite && aspect > 0 ? aspect : 1,
        timestampMs: timestamp,
      ),
    ));
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await _task.dispose();
    } finally {
      final converter = _converter;
      if (converter != null) {
        // A startup failure has already been reported through the task stream.
        unawaited(
          converter.then<void>((worker) => worker.close(), onError: (_) {}),
        );
      }
      await _subscription.cancel();
      if (!_controller.isClosed) await _controller.close();
    }
  }
}

/// Reuses one worker for pixel conversion. MediaPipe's live-stream limiter
/// invokes the producer only for frames that have a slot for inference.
class _CameraFrameConverter {
  _CameraFrameConverter(this._isolate, this._requests);

  final Isolate _isolate;
  final SendPort _requests;

  static Future<_CameraFrameConverter> start() async {
    final ready = ReceivePort();
    try {
      final isolate = await Isolate.spawn(_run, ready.sendPort);
      return _CameraFrameConverter(isolate, await ready.first as SendPort);
    } finally {
      ready.close();
    }
  }

  static void _run(SendPort ready) {
    final requests = ReceivePort();
    ready.send(requests.sendPort);
    requests.listen((message) {
      final (CameraImage image, int degrees, SendPort reply) =
          message as (CameraImage, int, SendPort);
      try {
        reply.send(visionImageFromCamera(image, rotationDegrees: degrees));
      } catch (error, stack) {
        reply.send(RemoteError('$error', '$stack'));
      }
    });
  }

  Future<VisionImage> convert(CameraImage image, int degrees) async {
    final reply = ReceivePort();
    try {
      _requests.send((image, degrees, reply.sendPort));
      final result = await reply.first;
      if (result is RemoteError) throw result;
      return result as VisionImage;
    } finally {
      reply.close();
    }
  }

  void close() => _isolate.kill();
}

/// Converts a camera frame into an upright RGB MediaPipe image, rotating it
/// [rotationDegrees] clockwise during colour conversion. Large frames are
/// subsampled by two, which keeps conversion fast while still exceeding the
/// 256 px resolution the landmark model works at.
VisionImage visionImageFromCamera(
  CameraImage image, {
  required int rotationDegrees,
}) {
  final step = image.width >= 1280 ? 2 : 1;
  final turns = (rotationDegrees ~/ 90) % 4;
  final planes = image.planes;

  final UprightRgb rgb;
  if (image.format.group == ImageFormatGroup.bgra8888 && planes.length == 1) {
    rgb = packed4ToRgb(
      width: image.width,
      height: image.height,
      bytes: planes.single.bytes,
      rowStride: planes.single.bytesPerRow,
      isRgba: image.format.raw == 'RGBA',
      quarterTurns: turns,
    );
  } else if (planes.length >= 3) {
    rgb = yuv420ToRgb(
      width: image.width,
      height: image.height,
      y: planes[0].bytes,
      u: planes[1].bytes,
      v: planes[2].bytes,
      yRowStride: planes[0].bytesPerRow,
      uvRowStride: planes[1].bytesPerRow,
      yPixelStride: planes[0].bytesPerPixel ?? 1,
      uvPixelStride: planes[1].bytesPerPixel ?? 1,
      step: step,
      quarterTurns: turns,
    );
  } else if (planes.length == 1) {
    rgb = nv21ToRgb(
      width: image.width,
      height: image.height,
      bytes: planes[0].bytes,
      rowStride: planes[0].bytesPerRow,
      step: step,
      quarterTurns: turns,
    );
  } else {
    throw StateError('Unsupported camera format: ${image.format.group}');
  }
  return VisionImage.fromPixels(
    pixels: rgb.pixels,
    width: rgb.width,
    height: rgb.height,
    format: VisionPixelFormat.rgb,
  );
}
