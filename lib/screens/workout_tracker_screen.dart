import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/app_database.dart';
import '../services/pose_detector_service.dart';
import '../utils/app_colors.dart';
import '../utils/pose_painter.dart';

class WorkoutTrackerScreen extends StatefulWidget {
  const WorkoutTrackerScreen({
    super.key,
    required this.exerciseType,
    required this.title,
    required this.isPlank,
  });

  final String exerciseType;
  final String title;
  final bool isPlank;

  @override
  State<WorkoutTrackerScreen> createState() => _WorkoutTrackerScreenState();
}

class _WorkoutTrackerScreenState extends State<WorkoutTrackerScreen> {
  final PoseDetectorService _poseDetector = PoseDetectorService();
  CameraController? _cameraController;
  Pose? _currentPose;
  Timer? _timer;
  bool _isDisposed = false;
  bool _isCameraLoading = false;
  bool _isCameraReady = false;
  bool _isDetecting = false;
  bool _isStarted = false;
  int? _countdownSeconds;
  bool _isPaused = false;
  bool _isSaving = false;
  bool _isGoodForm = false;
  bool _isCapturingCalibration = false;
  bool _hasStartCapture = false;
  bool _hasBentCapture = false;
  int _elapsedSeconds = 0;
  int _reps = 0;
  int _holdSeconds = 0;
  int _lastProcessTime = 0;
  DateTime? _lastPoseAt;
  String? _cameraError;
  String _feedback = 'Position your full body sideways to the camera.';
  String _calibrationMessage = 'Capture the start and lowered positions.';
  Timer? _calibrationTimer;
  Timer? _countdownTimer;

  bool get _supportsCalibration =>
      widget.exerciseType == 'sitUp' || widget.exerciseType == 'squat';

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
      widget.exerciseType == 'squat'
          ? [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    _startCamera();
  }

  Future<void> _startCamera() async {
    if (_isCameraLoading || _isCameraReady) return;
    setState(() {
      _isCameraLoading = true;
      _cameraError = null;
    });

    CameraController? controller;
    try {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        throw StateError('Camera permission was denied.');
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera was found.');
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => throw StateError('No front camera was found.'),
      );
      controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;
      await controller.startImageStream(_processCameraImage);
      if (!mounted) return;
      setState(() {
        _isCameraLoading = false;
        _isCameraReady = true;
      });
    } catch (error) {
      try {
        await controller?.dispose();
      } catch (_) {}
      _cameraController = null;
      if (!mounted) return;
      setState(() {
        _isCameraLoading = false;
        _cameraError = error.toString();
      });
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    final controller = _cameraController;
    if (_isDisposed || !mounted || controller == null || _isDetecting) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastProcessTime < 100) return;
    _lastProcessTime = now;
    _isDetecting = true;
    try {
      final pose = await _poseDetector.detectPose(
        image,
        controller.description,
        controller.value.deviceOrientation,
        updatePushUpStatus: false,
      );
      if (_isDisposed || !mounted) return;
      _lastPoseAt = pose == null ? null : DateTime.now();
      if (!_isCapturingCalibration) {
        final previousStatus = _poseDetector.getStabilizedStatus();
        final status = _poseDetector.updateWorkoutStatus(
          pose,
          widget.exerciseType,
        );
        if (_isStarted &&
            !_isPaused &&
            !widget.isPlank &&
            previousStatus == PushUpStatus.down &&
            status == PushUpStatus.up &&
            _poseDetector.canCount(
              minimumInterval: widget.exerciseType == 'squat'
                  ? const Duration(milliseconds: 350)
                  : null,
            )) {
          _reps++;
        }
      }
      setState(() {
        _currentPose = pose;
        _feedback = _isCapturingCalibration
            ? _calibrationMessage
            : _poseDetector.workoutFeedback;
        _isGoodForm = _poseDetector.isWorkoutGoodForm;
      });
    } catch (error) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isGoodForm = false;
          _feedback = 'Pose detection failed: $error';
        });
      }
    } finally {
      _isDetecting = false;
    }
  }

  void _captureCalibrationPosition(CalibrationPosition position) {
    if (_isCapturingCalibration || _isStarted) return;
    _poseDetector.startCalibrationCapture(
      position,
      exerciseType: widget.exerciseType,
    );
    setState(() {
      _isCapturingCalibration = true;
      if (position == CalibrationPosition.extended) {
        _hasStartCapture = false;
      } else {
        _hasBentCapture = false;
      }
      _calibrationMessage = position == CalibrationPosition.extended
          ? (widget.exerciseType == 'squat'
                ? 'Hold the standing position for 2 seconds...'
                : 'Hold the lying start position for 2 seconds...')
          : (widget.exerciseType == 'squat'
                ? 'Hold the squat position for 2 seconds...'
                : 'Hold the raised sit-up position for 2 seconds...');
      _feedback = _calibrationMessage;
    });

    _calibrationTimer?.cancel();
    _calibrationTimer = Timer(const Duration(seconds: 2), () {
      final samples = _poseDetector.finishCalibrationCapture();
      if (!mounted) return;
      setState(() {
        _isCapturingCalibration = false;
        if (samples < 5) {
          _calibrationMessage =
              'Pose not detected clearly. Reposition and capture again.';
          _feedback = _calibrationMessage;
          return;
        }
        if (position == CalibrationPosition.extended) {
          _hasStartCapture = true;
          _calibrationMessage =
              'Start position saved. Now capture the lowered position.';
        } else {
          _hasBentCapture = true;
          _calibrationMessage =
              'Lowered position saved. Apply calibration to start.';
        }
        _feedback = _calibrationMessage;
      });
    });
  }

  void _startWorkout({required bool useCalibration}) {
    if (_isCapturingCalibration || _countdownSeconds != null) return;
    if (useCalibration && !_poseDetector.applyCalibration()) {
      setState(() {
        _hasBentCapture = false;
        _calibrationMessage =
            'Positions are too similar. Capture a more distinct start and lowered position.';
        _feedback = _calibrationMessage;
      });
      return;
    }
    if (!useCalibration) _poseDetector.clearCalibration();
    _poseDetector.resetRepTracking();
    setState(() {
      _isStarted = false;
      _countdownSeconds = 10;
      _isPaused = false;
      _elapsedSeconds = 0;
      _reps = 0;
      _holdSeconds = 0;
      _feedback = 'Get ready! Counting starts after the countdown.';
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = _countdownSeconds!;
      if (remaining <= 1) {
        timer.cancel();
        _poseDetector.resetRepTracking();
        setState(() {
          _countdownSeconds = null;
          _isStarted = true;
          _feedback = 'Show your full body from the side.';
        });
        _startSessionTimer();
        return;
      }
      setState(() => _countdownSeconds = remaining - 1);
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    setState(() {
      _countdownSeconds = null;
      _isStarted = false;
    });
  }

  void _startSessionTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isStarted || _isPaused) return;
      setState(() {
        _elapsedSeconds++;
        if (widget.isPlank && _poseDetector.isWorkoutGoodForm && _isPoseFresh) {
          _holdSeconds++;
        }
      });
    });
  }

  void _togglePause() {
    setState(() => _isPaused = !_isPaused);
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Future<void> _finishWorkout() async {
    if (!_isStarted || _isSaving) return;
    final user = AppDatabase.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save your workout.')),
      );
      return;
    }

    _timer?.cancel();
    setState(() => _isSaving = true);
    try {
      await AppDatabase.saveWorkoutSession(
        userId: user.id,
        exerciseType: widget.exerciseType,
        pushUps: 0,
        pullUps: 0,
        reps: _reps,
        holdSeconds: _holdSeconds,
        duration: '${_elapsedSeconds ~/ 60}m ${_elapsedSeconds % 60}s',
        durationSeconds: _elapsedSeconds,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${widget.title} session saved.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (!_isPaused) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted || _isPaused) return;
          setState(() {
            _elapsedSeconds++;
            if (widget.isPlank &&
                _poseDetector.isWorkoutGoodForm &&
                _isPoseFresh) {
              _holdSeconds++;
            }
          });
        });
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save workout: $error')));
    }
  }

  bool get _isPoseFresh =>
      _lastPoseAt != null &&
      DateTime.now().difference(_lastPoseAt!) <= const Duration(seconds: 1);

  /// Hentikan stream dulu, baru tutup controller dan detector.
  Future<void> _shutdownCamera() async {
    final c = _cameraController;
    _cameraController = null;
    try {
      if (c != null && c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    try {
      await c?.dispose();
    } catch (_) {}
    _poseDetector.dispose();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _calibrationTimer?.cancel();
    _countdownTimer?.cancel();
    _timer?.cancel();
    _shutdownCamera();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: _isCameraReady,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: _isCameraReady ? Colors.transparent : Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: _isCameraReady && _cameraController != null
          ? _buildCameraView()
          : SafeArea(child: _buildCameraSetup()),
    );
  }

  Widget _buildCameraSetup() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            _cameraError == null
                ? Icons.camera_alt_rounded
                : Icons.error_outline_rounded,
            size: 72,
            color: _cameraError == null ? AppColors.green : Colors.redAccent,
          ),
          const SizedBox(height: 24),
          const Text(
            'Opening camera',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _cameraError ??
                'Allow camera access and keep your full body in view.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          if (_cameraError != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isCameraLoading ? null : _startCamera,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ] else if (_isCameraLoading) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  Widget _buildCameraView() {
    final controller = _cameraController!;
    final previewSize = controller.value.previewSize;
    final isPortrait = widget.exerciseType == 'squat';
    final previewAspectRatio = isPortrait
        ? 1 / controller.value.aspectRatio
        : controller.value.aspectRatio;
    final isPlank = widget.isPlank;
    final count = isPlank ? _holdSeconds : _reps;
    final label = isPlank ? 'HOLD SECONDS' : 'REPS';

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: previewAspectRatio,
            child: CameraPreview(controller),
          ),
        ),
        if (_currentPose != null && previewSize != null)
          Center(
            child: AspectRatio(
              aspectRatio: previewAspectRatio,
              child: CustomPaint(
                painter: PosePainter(
                  pose: _currentPose,
                  imageSize: isPortrait
                      ? Size(previewSize.height, previewSize.width)
                      : Size(previewSize.width, previewSize.height),
                  isGoodForm: _isGoodForm,
                  isFrontCamera:
                      controller.description.lensDirection ==
                      CameraLensDirection.front,
                ),
              ),
            ),
          ),
        Positioned(
          top: 0,
          left: 16,
          right: 16,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: kToolbarHeight + 8),
              child: Row(
                children: [
                  _cameraStat(label, '$count'),
                  const SizedBox(width: 10),
                  _cameraStat('TIME', _formatDuration(_elapsedSeconds)),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _feedback,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isGoodForm ? Colors.greenAccent : Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_countdownSeconds != null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _cancelCountdown,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        child: const Text('Cancel countdown'),
                      ),
                    )
                  else if (!_isStarted)
                    _supportsCalibration
                        ? _buildCalibrationControls()
                        : SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isCapturingCalibration
                                  ? null
                                  : () => _startWorkout(useCalibration: false),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.green,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Start (10s countdown)'),
                            ),
                          )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isSaving ? null : _togglePause,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            child: Text(_isPaused ? 'Resume' : 'Pause'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isSaving ? null : _finishWorkout,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.green,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              _isSaving ? 'Saving...' : 'Finish Workout',
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_countdownSeconds != null)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black54,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$_countdownSeconds',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 100,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'Get ready',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _cancelCountdown,
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCalibrationControls() {
    final positionName = widget.exerciseType == 'squat'
        ? 'standing / squat'
        : 'lying / raised';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _calibrationMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isCapturingCalibration
                      ? null
                      : () => _captureCalibrationPosition(
                          CalibrationPosition.extended,
                        ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  child: Text(
                    _hasStartCapture
                        ? '✓ Start ($positionName)'
                        : '1. Start ($positionName)',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _isCapturingCalibration
                      ? null
                      : () => _captureCalibrationPosition(
                          CalibrationPosition.bent,
                        ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  child: Text(
                    _hasBentCapture ? '✓ Lowered' : '2. Lowered',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              if (_hasStartCapture && _hasBentCapture) ...[
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isCapturingCalibration
                        ? null
                        : () => _startWorkout(useCalibration: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Calibrate & Start'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: ElevatedButton(
                  onPressed: _isCapturingCalibration
                      ? null
                      : () => _startWorkout(useCalibration: false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Start (10s countdown)'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cameraStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
