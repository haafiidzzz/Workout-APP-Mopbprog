                                import 'dart:math' as math;

                                import 'package:camera/camera.dart';
                                import 'package:flutter/foundation.dart';
                                import 'package:flutter/services.dart';
                                import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

                                enum PushUpStatus { notDetected, wrongForm, up, down, inProgress }

                                enum CalibrationPosition { extended, bent }

                                class PoseDetectorService {
                                  PoseDetectorService({this.isPullUp = false});

                                  /// true = pull-up, false = push-up
                                  final bool isPullUp;

                                  // Kalau HP terasa lag, ganti ke PoseDetectionModel.base
                                  final PoseDetector _poseDetector = PoseDetector(
                                    options: PoseDetectorOptions(
                                      mode: PoseDetectionMode.stream,
                                      model: PoseDetectionModel.accurate,
                                    ),
                                  );

                                  // ===================== Konfigurasi =====================
                                  static const Duration _minTimeBetweenCounts = Duration(milliseconds: 800);

                                  static const double _extendedAngle = 150.0; // lengan lurus
                                  double get _bentAngle => isPullUp ? 90.0 : 100.0; // lengan ditekuk
                                  double? _calibratedExtendedAngle;
                                  double? _calibratedBentAngle;
                                  double get _activeExtendedAngle => _calibratedExtendedAngle ?? _extendedAngle;
                                  double get _activeBentAngle => _calibratedBentAngle ?? _bentAngle;

                                  static const int _requiredPhaseFrames = 3;
                                  static const double _minLikelihood = 0.6;
                                  static const double _landmarkAlpha = 0.5; // bobot posisi lama
                                  static const int _maxLostFrames = 8; // toleransi frame hilang
                                  static const int _maxBadFormFrames =
                                      4; // frame berturut-turut sebelum wrongForm
                                  static const double _minBackAngle = 155.0; // push-up: punggung lurus

                                  // ===================== State =====================
                                  bool _isProcessing = false;

                                  PushUpStatus? _phase;
                                  PushUpStatus? _candidatePhase;
                                  int _candidatePhaseFrames = 0;
                                  PushUpStatus _currentStatus = PushUpStatus.notDetected;

                                  DateTime? _lastCountTime;
                                  int _lostFrames = 0;
                                  int _badFormFrames = 0;
                                  int _workoutGoodFormFrames = 0;
                                  bool _isWorkoutGoodForm = false;
                                  String _workoutFeedback = 'Show your full body from the side.';
                                  Pose? _lastPose;

                                  final Map<PoseLandmarkType, PoseLandmark> _smoothed = {};
                                  CalibrationPosition? _calibrationTarget;
                                  String? _calibrationExerciseType;
                                  final List<double> _calibrationSamples = [];
                                  final List<double> _extendedSamples = [];
                                  final List<double> _bentSamples = [];

                                  // ===================== Deteksi =====================
                                  Future<Pose?> detectPose(
                                    CameraImage image,
                                    CameraDescription camera,
                                    DeviceOrientation deviceOrientation, {
                                    bool updatePushUpStatus = true,
                                  }) async {
                                    if (_isProcessing) return _lastPose;
                                    _isProcessing = true;

                                    try {
                                      final rotation = _getImageRotation(camera, deviceOrientation);
                                      final frame = _buildInputBytes(image);

                                      final inputImage = InputImage.fromBytes(
                                        bytes: frame.bytes,
                                        metadata: InputImageMetadata(
                                          // Ukuran gambar ASLI (tanpa swap), rotasi diurus lewat `rotation`
                                          size: Size(image.width.toDouble(), image.height.toDouble()),
                                          rotation: rotation,
                                          format: InputImageFormat.nv21,
                                          bytesPerRow: frame.bytesPerRow,
                                        ),
                                      );

                                      final poses = await _poseDetector.processImage(inputImage);
                                      if (poses.isEmpty) return _handleLost();

                                      final pose = _smoothPose(poses.first);
                                      if (_calibrationTarget != null) {
                                        final angle = _calibrationExerciseType == null
                                            ? _measureArmAngle(pose)
                                            : _measureWorkoutAngle(pose, _calibrationExerciseType!);
                                        if (angle != null) _calibrationSamples.add(angle);
                                        _lostFrames = 0;
                                        _lastPose = pose;
                                        _currentStatus = angle == null
                                            ? PushUpStatus.notDetected
                                            : PushUpStatus.inProgress;
                                        return pose;
                                      }

                                      if (updatePushUpStatus) {
                                        final status = _updateStatus(pose);
                                        if (status == null) return _handleLost();
                                        _currentStatus = status;
                                      }
                                      _lostFrames = 0;
                                      _lastPose = pose;
                                      return pose;
                                    } catch (e) {
                                      debugPrint('Error detecting pose: $e');
                                      return _handleLost();
                                    } finally {
                                      _isProcessing = false;
                                    }
                                  }

                                  /// Kalau pose hilang sebentar, pakai pose terakhir dulu.
                                  /// Reset hanya kalau hilang lebih dari _maxLostFrames frame berturut-turut.
                                  Pose? _handleLost() {
                                    _lostFrames++;
                                    if (_lostFrames > _maxLostFrames) {
                                      _resetTracking();
                                      return null;
                                    }
                                    return _lastPose;
                                  }

                                  // ===================== Rotasi & bytes =====================
                                  InputImageRotation _getImageRotation(
                                    CameraDescription camera,
                                    DeviceOrientation orientation,
                                  ) {
                                    int deviceDegrees;
                                    switch (orientation) {
                                      case DeviceOrientation.portraitUp:
                                        deviceDegrees = 0;
                                        break;
                                      case DeviceOrientation.landscapeLeft:
                                        deviceDegrees = 90;
                                        break;
                                      case DeviceOrientation.portraitDown:
                                        deviceDegrees = 180;
                                        break;
                                      case DeviceOrientation.landscapeRight:
                                        deviceDegrees = 270;
                                        break;
                                    }

                                    final sensorOrientation = camera.sensorOrientation;
                                    int rotation;
                                    if (camera.lensDirection == CameraLensDirection.front) {
                                      rotation = (sensorOrientation + deviceDegrees) % 360;
                                    } else {
                                      rotation = (sensorOrientation - deviceDegrees + 360) % 360;
                                    }

                                    switch (rotation) {
                                      case 90:
                                        return InputImageRotation.rotation90deg;
                                      case 180:
                                        return InputImageRotation.rotation180deg;
                                      case 270:
                                        return InputImageRotation.rotation270deg;
                                      default:
                                        return InputImageRotation.rotation0deg;
                                    }
                                  }

                                  /// Menghasilkan byte NV21 tanpa padding.
                                  /// - 1 plane (ImageFormatGroup.nv21): pakai langsung, strip padding kalau ada.
                                  /// - 3 plane (YUV420): gabungkan manual jadi NV21.
                                  ({Uint8List bytes, int bytesPerRow}) _buildInputBytes(CameraImage image) {
                                    final int w = image.width;
                                    final int h = image.height;

                                    if (image.planes.length == 1) {
                                      final plane = image.planes.first;
                                      final int stride = plane.bytesPerRow;
                                      if (stride == w) {
                                        return (bytes: plane.bytes, bytesPerRow: w);
                                      }

                                      final out = Uint8List(w * h + (w * h ~/ 2));
                                      int idx = 0;
                                      for (int row = 0; row < h; row++) {
                                        out.setRange(idx, idx + w, plane.bytes, row * stride);
                                        idx += w;
                                      }
                                      final int uvStart = stride * h;
                                      for (int row = 0; row < h ~/ 2; row++) {
                                        out.setRange(idx, idx + w, plane.bytes, uvStart + row * stride);
                                        idx += w;
                                      }
                                      return (bytes: out, bytesPerRow: w);
                                    }

                                    // Fallback: 3 plane (Y, U, V)
                                    final out = Uint8List(w * h + (w * h ~/ 2));
                                    int idx = 0;

                                    final yPlane = image.planes[0];
                                    for (int row = 0; row < h; row++) {
                                      out.setRange(idx, idx + w, yPlane.bytes, row * yPlane.bytesPerRow);
                                      idx += w;
                                    }

                                    final uPlane = image.planes[1];
                                    final vPlane = image.planes[2];
                                    final int uvH = h ~/ 2;
                                    final int uvW = w ~/ 2;
                                    final int uPixel = uPlane.bytesPerPixel ?? 1;
                                    final int vPixel = vPlane.bytesPerPixel ?? 1;
                                    for (int row = 0; row < uvH; row++) {
                                      for (int col = 0; col < uvW; col++) {
                                        out[idx++] = vPlane.bytes[row * vPlane.bytesPerRow + col * vPixel];
                                        out[idx++] = uPlane.bytes[row * uPlane.bytesPerRow + col * uPixel];
                                      }
                                    }
                                    return (bytes: out, bytesPerRow: w);
                                  }

                                  // ===================== Smoothing landmark =====================
                                  Pose _smoothPose(Pose pose) {
                                    final result = <PoseLandmarkType, PoseLandmark>{};
                                    pose.landmarks.forEach((type, l) {
                                      final prev = _smoothed[type];
                                      final double x = prev == null
                                          ? l.x
                                          : prev.x * _landmarkAlpha + l.x * (1 - _landmarkAlpha);
                                      final double y = prev == null
                                          ? l.y
                                          : prev.y * _landmarkAlpha + l.y * (1 - _landmarkAlpha);
                                      final smoothed = PoseLandmark(
                                        type: type,
                                        x: x,
                                        y: y,
                                        z: l.z,
                                        likelihood: l.likelihood,
                                      );
                                      _smoothed[type] = smoothed;
                                      result[type] = smoothed;
                                    });
                                    return Pose(landmarks: result);
                                  }

                                  // ===================== Status & hitung rep =====================
                                  PushUpStatus getStabilizedStatus() => _currentStatus;
                                  bool get isWorkoutGoodForm => _isWorkoutGoodForm;
                                  String get workoutFeedback => _workoutFeedback;

                                  bool get hasCalibration =>
                                      _calibratedExtendedAngle != null && _calibratedBentAngle != null;

                                  void startCalibrationCapture(
                                    CalibrationPosition position, {
                                    String? exerciseType,
                                  }) {
                                    _calibrationTarget = position;
                                    _calibrationExerciseType = exerciseType;
                                    _calibrationSamples.clear();
                                    if (position == CalibrationPosition.extended) {
                                      _extendedSamples.clear();
                                    } else {
                                      _bentSamples.clear();
                                    }
                                  }

                                  int finishCalibrationCapture() {
                                    final position = _calibrationTarget;
                                    _calibrationTarget = null;
                                    _calibrationExerciseType = null;
                                    if (position == null) return 0;

                                    final samples = List<double>.from(_calibrationSamples);
                                    if (samples.length < 5) return samples.length;

                                    samples.sort();
                                    final median = samples[samples.length ~/ 2];
                                    if (position == CalibrationPosition.extended) {
                                      _extendedSamples
                                        ..clear()
                                        ..add(median);
                                    } else {
                                      _bentSamples
                                        ..clear()
                                        ..add(median);
                                    }
                                    return samples.length;
                                  }

                                  bool applyCalibration() {
                                    if (_extendedSamples.isEmpty || _bentSamples.isEmpty) return false;
                                    final extended = _extendedSamples.single;
                                    final bent = _bentSamples.single;
                                    final thresholds = calibrationThresholds(
                                      extendedAngle: extended,
                                      bentAngle: bent,
                                    );
                                    if (thresholds == null) return false;

                                    _calibratedBentAngle = thresholds.bent;
                                    _calibratedExtendedAngle = thresholds.extended;
                                    resetRepTracking();
                                    return true;
                                  }

                                  static ({double extended, double bent})? calibrationThresholds({
                                    required double extendedAngle,
                                    required double bentAngle,
                                  }) {
                                    if (!extendedAngle.isFinite ||
                                        !bentAngle.isFinite ||
                                        extendedAngle < 0 ||
                                        extendedAngle > 180 ||
                                        bentAngle < 0 ||
                                        bentAngle > 180) {
                                      return null;
                                    }

                                    final range = extendedAngle - bentAngle;
                                    if (range < 30) return null;

                                    return (bent: bentAngle + range * 0.35, extended: bentAngle + range * 0.75);
                                  }

                                  void clearCalibration() {
                                    _calibratedExtendedAngle = null;
                                    _calibratedBentAngle = null;
                                    _extendedSamples.clear();
                                    _bentSamples.clear();
                                    _calibrationSamples.clear();
                                    _calibrationTarget = null;
                                    _calibrationExerciseType = null;
                                    resetRepTracking();
                                  }

                                  void resetRepTracking() {
                                    _phase = null;
                                    _candidatePhase = null;
                                    _candidatePhaseFrames = 0;
                                    _badFormFrames = 0;
                                    _workoutGoodFormFrames = 0;
                                    _isWorkoutGoodForm = false;
                                    _workoutFeedback = 'Show your full body from the side.';
                                    _lostFrames = 0;
                                    _lastCountTime = null;
                                    _currentStatus = PushUpStatus.notDetected;
                                  }

                                  PushUpStatus updateWorkoutStatus(Pose? pose, String exerciseType) {
                                    if (pose == null) {
                                      _isWorkoutGoodForm = false;
                                      _workoutGoodFormFrames = 0;
                                      _workoutFeedback = 'Show your full body from the side.';
                                      _currentStatus = PushUpStatus.notDetected;
                                      return _currentStatus;
                                    }

                                    final lm = pose.landmarks;
                                    if (exerciseType == 'plank') {
                                      final leftAngle = _jointAngle(
                                        lm[PoseLandmarkType.leftShoulder],
                                        lm[PoseLandmarkType.leftHip],
                                        lm[PoseLandmarkType.leftAnkle],
                                      );
                                      final rightAngle = _jointAngle(
                                        lm[PoseLandmarkType.rightShoulder],
                                        lm[PoseLandmarkType.rightHip],
                                        lm[PoseLandmarkType.rightAnkle],
                                      );
                                      if (leftAngle == null && rightAngle == null) {
                                        _isWorkoutGoodForm = false;
                                        _workoutGoodFormFrames = 0;
                                        _workoutFeedback = 'Turn sideways and keep your body visible.';
                                      } else {
                                        final useLeft =
                                            leftAngle != null &&
                                            (rightAngle == null ||
                                                leftAngle.likelihood >= rightAngle.likelihood);
                                        final side = useLeft ? leftAngle : rightAngle!;
                                        final shoulder =
                                            lm[useLeft
                                                ? PoseLandmarkType.leftShoulder
                                                : PoseLandmarkType.rightShoulder]!;
                                        final ankle =
                                            lm[useLeft
                                                ? PoseLandmarkType.leftAnkle
                                                : PoseLandmarkType.rightAnkle]!;
                                        final bodyLength = math.sqrt(
                                          math.pow(shoulder.x - ankle.x, 2) + math.pow(shoulder.y - ankle.y, 2),
                                        );
                                        final isHorizontal =
                                            bodyLength > 0 && (shoulder.y - ankle.y).abs() <= bodyLength * 0.45;
                                        final goodForm = side.angle >= 150 && isHorizontal;
                                        _workoutGoodFormFrames = goodForm ? _workoutGoodFormFrames + 1 : 0;
                                        _isWorkoutGoodForm = _workoutGoodFormFrames >= _requiredPhaseFrames;
                                        _workoutFeedback = _isWorkoutGoodForm
                                            ? 'Plank form good. Keep holding!'
                                            : 'Keep your shoulders, hips, and ankles aligned.';
                                      }
                                      _currentStatus = PushUpStatus.inProgress;
                                      return _currentStatus;
                                    }

                                    final ({
                                      PoseLandmarkType first,
                                      PoseLandmarkType middle,
                                      PoseLandmarkType last,
                                      PoseLandmarkType rightFirst,
                                      PoseLandmarkType rightMiddle,
                                      PoseLandmarkType rightLast,
                                      double bentAngle,
                                      double extendedAngle,
                                    })
                                    exercise;
                                    switch (exerciseType) {
                                      case 'sitUp':
                                        exercise = (
                                          first: PoseLandmarkType.leftShoulder,
                                          middle: PoseLandmarkType.leftHip,
                                          last: PoseLandmarkType.leftKnee,
                                          rightFirst: PoseLandmarkType.rightShoulder,
                                          rightMiddle: PoseLandmarkType.rightHip,
                                          rightLast: PoseLandmarkType.rightKnee,
                                          bentAngle: 85,
                                          extendedAngle: 125,
                                        );
                                        break;
                                      case 'squat':
                                        exercise = (
                                          first: PoseLandmarkType.leftHip,
                                          middle: PoseLandmarkType.leftKnee,
                                          last: PoseLandmarkType.leftAnkle,
                                          rightFirst: PoseLandmarkType.rightHip,
                                          rightMiddle: PoseLandmarkType.rightKnee,
                                          rightLast: PoseLandmarkType.rightAnkle,
                                          bentAngle: 110,
                                          extendedAngle: 155,
                                        );
                                        break;
                                      default:
                                        _currentStatus = PushUpStatus.notDetected;
                                        _isWorkoutGoodForm = false;
                                        _workoutFeedback = 'Unsupported exercise.';
                                        return _currentStatus;
                                    }

                                    final left = _jointAngle(
                                      lm[exercise.first],
                                      lm[exercise.middle],
                                      lm[exercise.last],
                                    );
                                    final right = _jointAngle(
                                      lm[exercise.rightFirst],
                                      lm[exercise.rightMiddle],
                                      lm[exercise.rightLast],
                                    );
                                    if (left == null && right == null) {
                                      _currentStatus = PushUpStatus.notDetected;
                                      _isWorkoutGoodForm = false;
                                      _workoutFeedback = 'Turn sideways and keep your joints visible.';
                                      return _currentStatus;
                                    }

                                    final angle = _selectArmAngle(left, right);
                                    _updatePhase(
                                      angle,
                                      bentAngle: _calibratedBentAngle ?? exercise.bentAngle,
                                      extendedAngle: _calibratedExtendedAngle ?? exercise.extendedAngle,
                                    );
                                    _isWorkoutGoodForm = true;
                                    _currentStatus = _phase ?? PushUpStatus.inProgress;
                                    _workoutFeedback = switch (_currentStatus) {
                                      PushUpStatus.up =>
                                        exerciseType == 'sitUp'
                                            ? 'Lower your upper body.'
                                            : 'Stand upright, then squat.',
                                      PushUpStatus.down =>
                                        exerciseType == 'sitUp'
                                            ? 'Good curl. Return to the floor.'
                                            : 'Good depth, stand back up.',
                                      PushUpStatus.wrongForm => 'Check your form and try again.',
                                      PushUpStatus.notDetected => 'Show your full body from the side.',
                                      PushUpStatus.inProgress => 'Move through the full range of motion.',
                                    };
                                    return _currentStatus;
                                  }

                                  bool canCount({Duration? minimumInterval}) {
                                    final interval = minimumInterval ?? _minTimeBetweenCounts;
                                    final now = DateTime.now();
                                    if (_lastCountTime == null || now.difference(_lastCountTime!) >= interval) {
                                      _lastCountTime = now;
                                      return true;
                                    }
                                    return false;
                                  }

                                  /// Return null kalau lengan tidak terdeteksi dengan yakin.
                                  PushUpStatus? _updateStatus(Pose pose) {
                                    final lm = pose.landmarks;

                                    final left = _armAngle(
                                      lm[PoseLandmarkType.leftShoulder],
                                      lm[PoseLandmarkType.leftElbow],
                                      lm[PoseLandmarkType.leftWrist],
                                    );
                                    final right = _armAngle(
                                      lm[PoseLandmarkType.rightShoulder],
                                      lm[PoseLandmarkType.rightElbow],
                                      lm[PoseLandmarkType.rightWrist],
                                    );

                                    if (left == null && right == null) return null;

                                    _updatePhase(
                                      _selectArmAngle(left, right),
                                      bentAngle: _activeBentAngle,
                                      extendedAngle: _activeExtendedAngle,
                                    );

                                    // Cek punggung hanya untuk push-up
                                    if (!isPullUp) {
                                      _badFormFrames = _isBackBent(lm) ? _badFormFrames + 1 : 0;
                                      if (_badFormFrames >= _maxBadFormFrames) {
                                        return PushUpStatus.wrongForm;
                                      }
                                    }

                                    return _phase ?? PushUpStatus.inProgress;
                                  }

                                  double? _measureArmAngle(Pose pose) {
                                    final lm = pose.landmarks;
                                    final left = _armAngle(
                                      lm[PoseLandmarkType.leftShoulder],
                                      lm[PoseLandmarkType.leftElbow],
                                      lm[PoseLandmarkType.leftWrist],
                                    );
                                    final right = _armAngle(
                                      lm[PoseLandmarkType.rightShoulder],
                                      lm[PoseLandmarkType.rightElbow],
                                      lm[PoseLandmarkType.rightWrist],
                                    );
                                    if (left == null && right == null) return null;
                                    return _selectArmAngle(left, right);
                                  }

                                  double? _measureWorkoutAngle(Pose pose, String exerciseType) {
                                    final lm = pose.landmarks;
                                    final ({
                                      PoseLandmarkType first,
                                      PoseLandmarkType middle,
                                      PoseLandmarkType last,
                                      PoseLandmarkType rightFirst,
                                      PoseLandmarkType rightMiddle,
                                      PoseLandmarkType rightLast,
                                    })
                                    joints;
                                    switch (exerciseType) {
                                      case 'sitUp':
                                        joints = (
                                          first: PoseLandmarkType.leftShoulder,
                                          middle: PoseLandmarkType.leftHip,
                                          last: PoseLandmarkType.leftKnee,
                                          rightFirst: PoseLandmarkType.rightShoulder,
                                          rightMiddle: PoseLandmarkType.rightHip,
                                          rightLast: PoseLandmarkType.rightKnee,
                                        );
                                        break;
                                      case 'squat':
                                        joints = (
                                          first: PoseLandmarkType.leftHip,
                                          middle: PoseLandmarkType.leftKnee,
                                          last: PoseLandmarkType.leftAnkle,
                                          rightFirst: PoseLandmarkType.rightHip,
                                          rightMiddle: PoseLandmarkType.rightKnee,
                                          rightLast: PoseLandmarkType.rightAnkle,
                                        );
                                        break;
                                      default:
                                        return null;
                                    }

                                    final left = _jointAngle(
                                      lm[joints.first],
                                      lm[joints.middle],
                                      lm[joints.last],
                                    );
                                    final right = _jointAngle(
                                      lm[joints.rightFirst],
                                      lm[joints.rightMiddle],
                                      lm[joints.rightLast],
                                    );
                                    if (left == null && right == null) return null;
                                    return _selectArmAngle(left, right);
                                  }

                                  void _updatePhase(
                                    double angle, {
                                    required double bentAngle,
                                    required double extendedAngle,
                                  }) {
                                    final target = _getTargetPhase(
                                      angle,
                                      bentAngle: bentAngle,
                                      extendedAngle: extendedAngle,
                                    );
                                    if (target == null || target == _phase) {
                                      _candidatePhase = null;
                                      _candidatePhaseFrames = 0;
                                      return;
                                    }

                                    if (_candidatePhase == target) {
                                      _candidatePhaseFrames++;
                                    } else {
                                      _candidatePhase = target;
                                      _candidatePhaseFrames = 1;
                                    }

                                    if (_candidatePhaseFrames >= _requiredPhaseFrames) {
                                      _phase = target;
                                      _candidatePhase = null;
                                      _candidatePhaseFrames = 0;
                                    }
                                  }

                                  PushUpStatus? _getTargetPhase(
                                    double angle, {
                                    required double bentAngle,
                                    required double extendedAngle,
                                  }) {
                                    if (_phase == null) {
                                      return angle >= extendedAngle ? PushUpStatus.up : null;
                                    }
                                    if (_phase == PushUpStatus.up && angle <= bentAngle) {
                                      return PushUpStatus.down;
                                    }
                                    if (_phase == PushUpStatus.down && angle >= extendedAngle) {
                                      return PushUpStatus.up;
                                    }
                                    return null;
                                  }

                                  // ===================== Geometri =====================
                                  double getAngle(PoseLandmark first, PoseLandmark mid, PoseLandmark last) {
                                    double result =
                                        math.atan2(last.y - mid.y, last.x - mid.x) -
                                        math.atan2(first.y - mid.y, first.x - mid.x);
                                    result = result * 180.0 / math.pi;
                                    if (result < 0) result += 360;
                                    if (result > 180) result = 360 - result;
                                    return result;
                                  }

                                  bool _isReliable(PoseLandmark? l) =>
                                      l != null && l.likelihood >= _minLikelihood;

                                  ({double angle, double likelihood})? _armAngle(
                                    PoseLandmark? shoulder,
                                    PoseLandmark? elbow,
                                    PoseLandmark? wrist,
                                  ) {
                                    if (!_isReliable(shoulder) || !_isReliable(elbow) || !_isReliable(wrist)) {
                                      return null;
                                    }
                                    return (
                                      angle: getAngle(shoulder!, elbow!, wrist!),
                                      likelihood:
                                          (shoulder.likelihood + elbow.likelihood + wrist.likelihood) / 3,
                                    );
                                  }

                                  ({double angle, double likelihood})? _jointAngle(
                                    PoseLandmark? first,
                                    PoseLandmark? middle,
                                    PoseLandmark? last,
                                  ) {
                                    if (!_isReliable(first) || !_isReliable(middle) || !_isReliable(last)) {
                                      return null;
                                    }
                                    return (
                                      angle: getAngle(first!, middle!, last!),
                                      likelihood: (first.likelihood + middle.likelihood + last.likelihood) / 3,
                                    );
                                  }

                                  double _selectArmAngle(
                                    ({double angle, double likelihood})? left,
                                    ({double angle, double likelihood})? right,
                                  ) {
                                    if (left == null) return right!.angle;
                                    if (right == null) return left.angle;
                                    if ((left.angle - right.angle).abs() <= 35) {
                                      return (left.angle + right.angle) / 2;
                                    }
                                    return left.likelihood >= right.likelihood ? left.angle : right.angle;
                                  }

                                  /// Punggung dianggap bengkok kalau sudut bahu-pinggul-pergelangan kaki
                                  /// di sisi yang paling jelas terlihat < _minBackAngle.
                                  bool _isBackBent(Map<PoseLandmarkType, PoseLandmark> lm) {
                                    double? bestAngle;
                                    double bestLikelihood = 0;

                                    void check(PoseLandmarkType s, PoseLandmarkType h, PoseLandmarkType a) {
                                      final shoulder = lm[s];
                                      final hip = lm[h];
                                      final ankle = lm[a];
                                      if (!_isReliable(shoulder) || !_isReliable(hip) || !_isReliable(ankle)) {
                                        return;
                                      }
                                      final likelihood =
                                          (shoulder!.likelihood + hip!.likelihood + ankle!.likelihood) / 3;
                                      if (likelihood > bestLikelihood) {
                                        bestLikelihood = likelihood;
                                        bestAngle = getAngle(shoulder, hip, ankle);
                                      }
                                                                                    }

                                    check(
                                      PoseLandmarkType.leftShoulder,
                                      PoseLandmarkType.leftHip,
                                      PoseLandmarkType.leftAnkle,
                                    );
                                    check(
                                      PoseLandmarkType.rightShoulder,
                                      PoseLandmarkType.rightHip,
                                      PoseLandmarkType.rightAnkle,
                                    );

                                    if (bestAngle == null) {
                                      return false; // tidak bisa dinilai, jangan salahkan user
                                    }
                                    return bestAngle! < _minBackAngle;
                                  }

                                  // ===================== Lifecycle =====================
                                  void _resetTracking() {
                                    _phase = null;
                                    _candidatePhase = null;
                                    _candidatePhaseFrames = 0;
                                    _badFormFrames = 0;
                                    _workoutGoodFormFrames = 0;
                                    _isWorkoutGoodForm = false;
                                    _lostFrames = 0;
                                    _lastPose = null;
                                    _smoothed.clear();
                                    _currentStatus = PushUpStatus.notDetected;
                                  }

                                  void dispose() {
                                    _poseDetector.close();
                                  }
                                }
