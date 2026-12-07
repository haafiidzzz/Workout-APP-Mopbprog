import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/pose/body_pose.dart';
import '../services/pose/camera_geometry.dart';
import '../services/pose/exercise_tracker.dart';
import '../services/pose/pose_estimator.dart';
import '../services/pose/pose_overlay.dart';
import '../services/voice_coach.dart';
import '../utils/app_colors.dart';
import '../utils/exercise_demo_icon.dart';
import '../utils/motion.dart';
import '../utils/pose_painter.dart';
import '../utils/uuid.dart';
import '../utils/workout_session_summary.dart';
import '../utils/workout_viewfinder.dart';
import 'workout_summary_screen.dart';

enum _CameraIssue { permissionDenied, permissionBlocked, noCamera, failed }

enum _Stage { setup, countdown, running, paused }

/// Live camera session for every exercise: pose tracking, calibration,
/// countdown, rep / hold counting, posture correction with voice, and finish.
class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({
    super.key,
    required this.exercise,
    this.estimatorFactory = MediaPipePoseEstimator.create,
    this.voiceCoach,
  });

  final Exercise exercise;
  final Future<PoseEstimator> Function() estimatorFactory;
  final VoiceCoach? voiceCoach;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen>
    with WidgetsBindingObserver {
  static const _countdownSeconds = 10;
  late final ExerciseTracker _tracker = ExerciseTracker(widget.exercise);
  late final VoiceCoach _coach = widget.voiceCoach ?? VoiceCoach();
  final Stopwatch _clock = Stopwatch()..start();
  final PoseOverlay _overlay = PoseOverlay();

  CameraController? _camera;
  DeviceOrientation? _cameraOrientation;
  Future<void>? _releasingCamera;
  PoseEstimator? _estimator;
  StreamSubscription<PoseSample>? _poseSub;
  bool _foreground = true;
  bool _starting = false;
  bool _disposed = false;
  _CameraIssue? _issue;
  String? _issueDetail;

  _Stage _stage = _Stage.setup;
  int? _countdown;
  bool _showCalibration = false;
  Timer? _countdownTimer;
  Timer? _ticker;
  Timer? _poseWatchdog;
  Timer? _calibrationTimer;
  CalibrationPosition? _capturing;
  String? _calibrationMessage;

  int? _lastProcessedFrameAt;
  int _ignoreFramesThrough = -1;
  int _countingSince = 0;
  ExerciseFrame? _frame;
  String? _lastCueKey;
  int _elapsedSeconds = 0;
  bool _finishing = false;
  String _sessionId = uuidV4();

  Exercise get _exercise => widget.exercise;
  WorkoutKind get _kind => WorkoutKind.fromDb(_exercise.name)!;
  bool get _isCounting => _stage == _Stage.running;
  bool get _hasSession => _stage == _Stage.running || _stage == _Stage.paused;
  int get _mainValue => _exercise.isHold ? _tracker.holdSeconds : _tracker.reps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(
      _exercise.usesPortrait
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    unawaited(_coach.init());
    _start();
  }

  // ---------------------------------------------------------------------------
  // Camera & pose pipeline
  // ---------------------------------------------------------------------------

  Future<void> _start() async {
    if (_disposed ||
        _finishing ||
        !_foreground ||
        _starting ||
        _camera != null) {
      return;
    }
    setState(() {
      _starting = true;
      _issue = null;
      _issueDetail = null;
    });
    CameraController? controller;
    var published = false;
    try {
      await _releasingCamera;
      if (_disposed || !_foreground) return;
      final permission = await Permission.camera.request();
      if (_disposed || !_foreground) return;
      if (!permission.isGranted) {
        _fail(
          permission.isPermanentlyDenied
              ? _CameraIssue.permissionBlocked
              : _CameraIssue.permissionDenied,
        );
        return;
      }

      final cameras = await availableCameras();
      if (_disposed || !_foreground) return;
      if (cameras.isEmpty) {
        _fail(_CameraIssue.noCamera);
        return;
      }
      // Pull-ups are filmed from further away with the main camera.
      final lens = _exercise == Exercise.pullUp
          ? CameraLensDirection.back
          : CameraLensDirection.front;
      final description = cameras.firstWhere(
        (c) => c.lensDirection == lens,
        orElse: () => cameras.first,
      );

      // Load the model first and keep it, so a camera failure never leaks it
      // and a camera restart (after backgrounding) reuses it.
      final estimator = _estimator ??= await widget.estimatorFactory();
      if (_disposed) {
        // dispose() may have run before the model finished loading.
        await estimator.dispose();
        return;
      }
      if (!_foreground) return;
      controller = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!kIsWeb &&
          _exercise == Exercise.pullUp &&
          !_disposed &&
          _foreground &&
          !_finishing) {
        await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      }
      if (_disposed || !_foreground || _finishing) {
        await controller.dispose();
        return;
      }

      _poseSub ??= estimator.poses.listen(
        _onPose,
        onError: (Object error) => _onTrackingError(estimator, error),
      );
      final activeCamera = _camera = controller;
      published = true;
      _cameraOrientation =
          controller.value.lockedCaptureOrientation ??
          controller.value.deviceOrientation;
      controller.addListener(_onCameraChanged);
      await controller.startImageStream((image) {
        if (identical(_camera, activeCamera)) {
          _onCameraImage(activeCamera, image);
        }
      });
      if (_disposed || !identical(_camera, activeCamera)) return;
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _poseWatchdog ??= Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => _expirePose(),
      );
    } catch (error) {
      if (controller != null && identical(_camera, controller)) {
        await _releaseCamera();
      } else if (controller != null && !published) {
        await _disposeCamera(controller);
      }
      if (_foreground) _fail(_CameraIssue.failed, '$error');
    } finally {
      if (!_disposed) {
        setState(() => _starting = false);
        if (_foreground && !_finishing && _camera == null && _issue == null) {
          unawaited(_start());
        }
      }
    }
  }

  void _fail(_CameraIssue issue, [String? detail]) {
    if (_disposed) return;
    setState(() {
      _issue = issue;
      _issueDetail = detail;
    });
  }

  void _onCameraChanged() {
    final camera = _camera?.value;
    final orientation =
        camera?.lockedCaptureOrientation ?? camera?.deviceOrientation;
    if (_disposed || orientation == null || orientation == _cameraOrientation) {
      return;
    }
    setState(() => _cameraOrientation = orientation);
    _invalidatePose();
  }

  void _onCameraImage(CameraController controller, CameraImage image) {
    final estimator = _estimator;
    if (_disposed ||
        !_foreground ||
        _stage == _Stage.paused ||
        estimator == null) {
      return;
    }
    final description = controller.description;
    final rotation = uprightRotationDegrees(
      width: image.width,
      height: image.height,
      sensorOrientation: description.sensorOrientation,
      isFrontCamera: description.lensDirection == CameraLensDirection.front,
      deviceOrientation: _cameraOrientation!,
    );
    try {
      estimator.submit(
        image,
        rotationDegrees: rotation,
        timestampMs: _clock.elapsedMilliseconds,
      );
    } catch (error) {
      _onTrackingError(estimator, error);
    }
  }

  void _onTrackingError(PoseEstimator estimator, Object error) {
    if (_disposed || !identical(_estimator, estimator)) return;
    unawaited(_poseSub?.cancel());
    _poseSub = null;
    _estimator = null;
    if (_isCounting) _setPaused(true);
    if (_stage == _Stage.countdown) _cancelCountdown();
    unawaited(_releaseCamera());
    unawaited(estimator.dispose());
    _fail(_CameraIssue.failed, 'Pose tracking stopped: $error');
  }

  void _onPose(PoseSample sample) {
    if (_disposed ||
        !_foreground ||
        _camera == null ||
        _stage == _Stage.paused) {
      return;
    }
    final now = _clock.elapsedMilliseconds;
    final t = sample.timestampMs;
    if (t <= _ignoreFramesThrough ||
        t <= (_lastProcessedFrameAt ?? -1) ||
        now - t > ExerciseTracker.maxHoldGapMs ||
        (_isCounting && t < _countingSince)) {
      return;
    }
    _lastProcessedFrameAt = t;
    _analyse(sample.pose, t);
  }

  void _invalidatePose() {
    _ignoreFramesThrough = _clock.elapsedMilliseconds;
    _lastProcessedFrameAt = null;
    if (!_disposed) {
      _tracker.resetTracking();
      _analyse(null, _ignoreFramesThrough);
    }
  }

  void _analyse(BodyPose? pose, int now) {
    final old = _frame;
    final oldValue = _mainValue;
    final frame = _tracker.update(
      pose,
      timestampMs: now,
      counting: _isCounting,
    );
    if (_hasSession) _coachFor(frame);
    _frame = frame;
    _overlay.update(pose);
    // High-frequency landmarks repaint only their own layer.
    if (old?.assessment != frame.assessment ||
        old?.cue != frame.cue ||
        old?.phase != frame.phase ||
        old?.holdValid != frame.holdValid ||
        oldValue != _mainValue) {
      setState(() {});
    }
  }

  void _coachFor(ExerciseFrame frame) {
    if (!_isCounting) return;
    final cue = frame.cue;
    final key = cue == null
        ? null
        : cue.kind == CueKind.range
        ? '${cue.name}#${frame.cueSerial}'
        : cue.name;
    if (_lastCueKey != null && _lastCueKey != key) {
      _coach.resolved(_lastCueKey!);
    }
    _lastCueKey = key;
    if (cue != null && key != null) _coach.correction(key, cue.message);
    if (frame.repCounted) _coach.count(_tracker.reps);
  }

  void _tick() {
    if (_disposed) return;
    if (_isCounting) setState(() => _elapsedSeconds++);
  }

  void _expirePose() {
    final last = _lastProcessedFrameAt;
    if (_disposed || _camera == null || last == null) return;
    final now = _clock.elapsedMilliseconds;
    if (now - last > ExerciseTracker.maxHoldGapMs) {
      _analyse(null, now);
    }
  }

  Future<void> _releaseCamera() {
    final controller = _camera;
    if (controller == null) return _releasingCamera ?? Future<void>.value();
    _camera = null;
    _cameraOrientation = null;
    controller.removeListener(_onCameraChanged);
    _invalidatePose();
    return _releasingCamera = _disposeCamera(controller);
  }

  Future<void> _disposeCamera(CameraController controller) async {
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      if (_stage == _Stage.running) _setPaused(true);
      if (_stage == _Stage.countdown) _cancelCountdown();
      unawaited(_releaseCamera());
    } else if (state == AppLifecycleState.resumed) {
      _foreground = true;
      _start();
    }
  }

  // ---------------------------------------------------------------------------
  // Session flow
  // ---------------------------------------------------------------------------

  void _capture(CalibrationPosition position) {
    if (_capturing != null || _stage != _Stage.setup) return;
    _tracker.beginCalibration(position);
    setState(() {
      _capturing = position;
      _calibrationMessage =
          'Hold the ${_positionName(position)} for 2 seconds...';
    });
    _calibrationTimer?.cancel();
    _calibrationTimer = Timer(const Duration(seconds: 2), () {
      final samples = _tracker.endCalibration();
      if (_disposed) return;
      setState(() {
        _capturing = null;
        _calibrationMessage = samples < 5
            ? 'Pose not clear enough. Adjust the camera and capture again.'
            : position == CalibrationPosition.extended
            ? 'Start position saved. Now capture the ${_positionName(CalibrationPosition.bent)}.'
            : 'Both positions saved. Tap Start calibrated when ready.';
      });
    });
  }

  String _positionName(CalibrationPosition p) => switch ((_exercise, p)) {
    (Exercise.pushUp, CalibrationPosition.extended) => 'arms-straight position',
    (Exercise.pushUp, CalibrationPosition.bent) => 'lowered position',
    (Exercise.pullUp, CalibrationPosition.extended) => 'hanging position',
    (Exercise.pullUp, CalibrationPosition.bent) => 'top position',
    (Exercise.sitUp, CalibrationPosition.extended) => 'lying position',
    (Exercise.sitUp, CalibrationPosition.bent) => 'raised position',
    (Exercise.squat, CalibrationPosition.extended) => 'standing position',
    (Exercise.squat, CalibrationPosition.bent) => 'squat position',
    (Exercise.plank, _) => 'plank position',
    (Exercise.gluteBridge, CalibrationPosition.extended) =>
      'hips-down position',
    (Exercise.gluteBridge, CalibrationPosition.bent) => 'hips-raised position',
    (Exercise.bicepsCurl, CalibrationPosition.extended) => 'arm-down position',
    (Exercise.bicepsCurl, CalibrationPosition.bent) => 'curl position',
    (Exercise.kneePushUp, CalibrationPosition.extended) =>
      'arms-straight position',
    (Exercise.kneePushUp, CalibrationPosition.bent) => 'lowered position',
    (Exercise.splitSquat, CalibrationPosition.extended) => 'tall split stance',
    (Exercise.splitSquat, CalibrationPosition.bent) => 'lowered split stance',
    (Exercise.standingKneeRaise, CalibrationPosition.extended) =>
      'both feet on the floor',
    (Exercise.standingKneeRaise, CalibrationPosition.bent) =>
      'knee-raised position',
    (Exercise.jumpingJack, _) => 'jumping jack position',
  };

  void _startCountdown({required bool useCalibration}) {
    if (_capturing != null || _stage != _Stage.setup) return;
    if (useCalibration && !_tracker.applyCalibration()) {
      setState(() {
        _calibrationMessage =
            'The two positions are too similar. Capture a deeper bent position.';
      });
      return;
    }
    if (!useCalibration) _tracker.clearCalibration();
    _coach.suspended = true;
    setState(() {
      _stage = _Stage.countdown;
      _countdown = _countdownSeconds;
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      final remaining = _countdown ?? 0;
      if (remaining > 1) {
        setState(() => _countdown = remaining - 1);
        return;
      }
      timer.cancel();
      // Results start at zero only once the session is active.
      _tracker.resetSession();
      _coach.suspended = false;
      _countingSince = _clock.elapsedMilliseconds;
      setState(() {
        _countdown = null;
        _stage = _Stage.running;
        _elapsedSeconds = 0;
        _sessionId = uuidV4();
        _lastCueKey = null;
      });
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _coach.stop();
    setState(() {
      _countdown = null;
      _stage = _Stage.setup;
    });
  }

  void _setPaused(bool paused) {
    if (!_hasSession) return;
    _coach.suspended = paused;
    if (!paused) _countingSince = _clock.elapsedMilliseconds;
    setState(() => _stage = paused ? _Stage.paused : _Stage.running);
    if (paused) _invalidatePose();
  }

  void _toggleVoice() {
    setState(() => _coach.muted = !_coach.isMuted);
  }

  Future<void> _finish() async {
    if (_finishing || !_hasSession) return;
    _finishing = true;
    _coach.suspended = true;
    _coach.stop();
    final result = WorkoutResult(
      sessionId: _sessionId,
      exercise: _exercise,
      reps: _tracker.reps,
      holdSeconds: _tracker.holdSeconds,
      durationSeconds: _elapsedSeconds,
    );
    setState(() => _stage = _Stage.paused);
    await _releaseCamera();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => WorkoutSummaryScreen(result: result),
      ),
    );
  }

  Future<bool> _confirmLeave() async {
    if (!_hasSession || (_tracker.reps == 0 && _tracker.holdSeconds == 0)) {
      return true;
    }
    final wasRunning = _stage == _Stage.running;
    if (wasRunning) _setPaused(true);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text(
          'This workout has not been saved. Tap Finish to save it, or leave '
          'to discard it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep training'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (leave != true && wasRunning && mounted) _setPaused(false);
    return leave == true;
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _calibrationTimer?.cancel();
    _ticker?.cancel();
    _poseWatchdog?.cancel();
    unawaited(_poseSub?.cancel());
    unawaited(_releaseCamera());
    _overlay.dispose();
    unawaited(_estimator?.dispose());
    unawaited(_coach.dispose());
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final controller = _camera;
    final ready =
        controller != null &&
        controller.value.isInitialized &&
        !_starting &&
        _issue == null;
    return PopScope(
      canPop: !_hasSession,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedSwitcher(
          duration: AppMotion.medium,
          transitionBuilder: AppMotion.fadeThrough,
          child: ready
              ? KeyedSubtree(
                  key: const ValueKey('camera'),
                  child: _buildCameraView(controller),
                )
              : KeyedSubtree(
                  key: ValueKey('setup-${_issue?.name}'),
                  child: _buildSetupView(),
                ),
        ),
      ),
    );
  }

  Widget _buildSetupView() {
    final issue = _issue;
    final (IconData icon, String title, String body) = switch (issue) {
      null => (
        Icons.camera_alt_rounded,
        'Starting camera',
        'Loading on-device pose tracking...',
      ),
      _CameraIssue.permissionDenied => (
        Icons.no_photography_rounded,
        'Camera permission needed',
        'Allow camera access so WorkoutX can count your workout. Video never '
            'leaves your phone.',
      ),
      _CameraIssue.permissionBlocked => (
        Icons.no_photography_rounded,
        'Camera access is turned off',
        'Enable the camera for WorkoutX in system settings, then try again.',
      ),
      _CameraIssue.noCamera => (
        Icons.videocam_off_rounded,
        'No camera available',
        'This device has no camera WorkoutX can use.',
      ),
      _CameraIssue.failed => (
        Icons.error_outline_rounded,
        'Camera could not start',
        _issueDetail ?? 'Close other camera apps and try again.',
      ),
    };
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: AppMotion.staggered([
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF151B12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: WorkoutViewfinder(
                    color: AppColors.green.withValues(alpha: .55),
                    child: SizedBox(
                      width: 152,
                      height: 108,
                      child: Icon(
                        icon,
                        size: 38,
                        color: issue == null ? AppColors.green : Colors.white70,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                if (issue != null) ...[
                  const SizedBox(height: 24),
                  if (issue == _CameraIssue.permissionBlocked)
                    _wideButton(
                      'Open settings',
                      Icons.settings_rounded,
                      () => openAppSettings(),
                    )
                  else if (issue != _CameraIssue.noCamera)
                    _wideButton('Try again', Icons.refresh_rounded, _start),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text(
                    'Back to workouts',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wideButton(String label, IconData icon, VoidCallback onPressed) {
    return PressableScale(
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraView(CameraController controller) {
    final aspect = previewAspectRatio(
      controller.value.aspectRatio,
      _cameraOrientation!,
    );
    final mirror = previewIsMirrored(
      isFrontCamera:
          controller.description.lensDirection == CameraLensDirection.front,
    );
    final assessment = _frame?.assessment ?? PoseAssessment.notReadable;
    if (_stage == _Stage.paused) return _buildPausedView(assessment);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Preview and skeleton share one cover-fitted box so they line up.
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: 1000 * aspect,
              height: 1000,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CameraPreview(controller),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: PosePainter(
                        poses: _overlay,
                        assessment: assessment,
                        mirror: mirror,
                      ),
                      willChange: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_stage == _Stage.setup) _buildPreparationOverlay(assessment),
        if (_stage == _Stage.running)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _buildTopBar(assessment),
                  const Spacer(),
                  _buildCuePanel(),
                  const SizedBox(height: 10),
                  _buildControls(),
                ],
              ),
            ),
          ),
        if (_stage == _Stage.countdown) _buildCountdownOverlay(),
      ],
    );
  }

  Widget _buildPausedView(PoseAssessment assessment) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _buildTopBar(assessment),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      children: [
                        const Text(
                          'REST',
                          style: TextStyle(
                            color: Colors.white70,
                            letterSpacing: 3,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          formatSeconds(_elapsedSeconds),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 52,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'Workout time so far',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          tileColor: AppPalette.dark.cardBackground,
                          leading: Theme(
                            data: ThemeData.dark(),
                            child: ExerciseDemoIcon(
                              exercise: _exercise,
                              size: 42,
                            ),
                          ),
                          title: const Text(
                            'RESUME MOVEMENT',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                          subtitle: Text(
                            _kind.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(PoseAssessment assessment) {
    final unit = _exercise.isHold ? 'sec hold' : 'reps';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _roundButton(
          Icons.arrow_back_ios_new_rounded,
          'Back',
          () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _kind.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _statusChip(assessment),
                  if (_stage != _Stage.paused)
                    _chip(
                      Icons.schedule_rounded,
                      formatSeconds(_elapsedSeconds),
                      Colors.blue,
                    ),
                ],
              ),
            ],
          ),
        ),
        _roundButton(
          _coach.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          _coach.isMuted ? 'Turn voice on' : 'Mute voice',
          _toggleVoice,
        ),
        const SizedBox(width: 10),
        // Main result: the most prominent number on screen.
        Semantics(
          liveRegion: true,
          label: '$_mainValue $unit',
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: PosePainter.colorFor(assessment),
                width: 2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopSwitcher(
                  value: _mainValue,
                  child: Text(
                    '$_mainValue',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
                Text(
                  unit,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusChip(PoseAssessment assessment) {
    final (String label, IconData icon) = switch (_stage) {
      _Stage.setup || _Stage.countdown => switch (assessment) {
        PoseAssessment.notReadable => (
          'Getting ready · pose not detected',
          Icons.visibility_off_rounded,
        ),
        _ => ('Getting ready · pose detected', Icons.visibility_rounded),
      },
      _Stage.paused => ('Paused', Icons.pause_rounded),
      _Stage.running => switch (assessment) {
        PoseAssessment.notReadable => (
          'Pose not detected',
          Icons.visibility_off_rounded,
        ),
        PoseAssessment.good => ('Good form', Icons.check_circle_rounded),
        PoseAssessment.needsCorrection => (
          'Needs correction',
          Icons.warning_amber_rounded,
        ),
      },
    };
    return _chip(icon, label, PosePainter.colorFor(assessment));
  }

  Widget _chip(IconData icon, String label, Color color) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback onPressed) {
    return PressableScale(
      scale: 0.9,
      child: Material(
        color: Colors.black.withValues(alpha: 0.5),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }

  /// The instruction currently shown (and spoken while the session runs).
  String _instruction() {
    if (_stage == _Stage.setup && _calibrationMessage != null) {
      return _calibrationMessage!;
    }
    if (_stage == _Stage.paused) return 'Paused. Tap Resume to continue.';
    final frame = _frame;
    final cue = frame?.cue;
    if (cue != null) return cue.message;
    if (frame == null || frame.assessment == PoseAssessment.notReadable) {
      return switch (_exercise) {
        Exercise.pullUp => CoachCue.showUpperBody.message,
        Exercise.jumpingJack => CoachCue.faceCamera.message,
        _ => 'Place the phone so your whole body is visible from the side.',
      };
    }
    if (_exercise.isHold) {
      return frame.holdValid ? 'Great plank. Keep holding!' : 'Hold steady...';
    }
    return switch (frame.phase) {
      RepPhase.waitingForStart =>
        _exercise == Exercise.pullUp
            ? CoachCue.hangFromBar.message
            : 'Get into the start position',
      RepPhase.start =>
        _stage == _Stage.running
            ? 'Ready. Start your rep'
            : 'Start position detected',
      RepPhase.moving => 'Keep going',
      RepPhase.bottom =>
        _exercise == Exercise.pullUp
            ? CoachCue.returnToHang.message
            : 'Good. Now return to the start',
    };
  }

  Widget _buildCuePanel() {
    final text = _instruction();
    final cue = _frame?.cue;
    final isCorrection =
        cue != null && cue.kind != CueKind.guidance && _hasSession;
    final color = isCorrection ? const Color(0xFFFF5252) : Colors.white;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: AnimatedContainer(
        duration: AppMotion.fast,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.7), width: 1.5),
        ),
        child: AnimatedSize(
          duration: AppMotion.fast,
          child: AnimatedSwitcher(
            duration: AppMotion.fast,
            child: Text(
              text,
              key: ValueKey(text),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreparationOverlay(PoseAssessment assessment) {
    final (status, symbol, accent) = switch (assessment) {
      PoseAssessment.notReadable => (
        'Frame your body',
        Icons.center_focus_strong_rounded,
        Colors.white70,
      ),
      PoseAssessment.good => (
        'Pose detected',
        Icons.check_circle_rounded,
        AppColors.green,
      ),
      PoseAssessment.needsCorrection => (
        'Adjust your form',
        Icons.info_outline_rounded,
        Colors.amberAccent,
      ),
    };
    final canCalibrate = _tracker.supportsCalibration;
    final busy = _capturing != null;
    final calibrated =
        _showCalibration &&
        _tracker.hasExtendedCapture &&
        _tracker.hasBentCapture;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth > 560 && box.maxWidth > 1.4 * box.maxHeight;
            return Column(
              children: [
                Row(
                  children: [
                    _roundButton(
                      Icons.arrow_back_ios_new_rounded,
                      'Back',
                      () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .75),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _kind.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _roundButton(
                      _coach.isMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      _coach.isMuted ? 'Turn voice on' : 'Mute voice',
                      _toggleVoice,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Align(
                    alignment: wide
                        ? Alignment.bottomRight
                        : Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 300 : 520),
                      child: SingleChildScrollView(
                        reverse: true,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xF0161914),
                            border: Border.all(color: Colors.white24),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(symbol, size: 20, color: accent),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _instruction(),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () => _startCountdown(
                                          useCalibration: calibrated,
                                        ),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: Text(
                                    calibrated
                                        ? 'Start calibrated'
                                        : 'Start workout',
                                  ),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                    backgroundColor: AppColors.green,
                                    foregroundColor: Colors.black,
                                    disabledBackgroundColor: Colors.white24,
                                    disabledForegroundColor: Colors.white70,
                                    textStyle: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Starts after a $_countdownSeconds-second countdown',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                if (canCalibrate)
                                  _buildCalibrationOptions(
                                    busy: busy,
                                    calibrated: calibrated,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCalibrationOptions({
    required bool busy,
    required bool calibrated,
  }) {
    final link = TextButton.styleFrom(foregroundColor: Colors.white);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TextButton.icon(
            onPressed: busy
                ? null
                : () => setState(() {
                    _showCalibration = !_showCalibration;
                    _calibrationMessage = null;
                  }),
            icon: Icon(
              _showCalibration ? Icons.expand_less_rounded : Icons.tune_rounded,
              size: 18,
            ),
            label: Text(
              _showCalibration ? 'Hide calibration' : 'Calibrate form',
            ),
            style: link,
          ),
        ),
        if (_showCalibration) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _controlButton(
                  _tracker.hasExtendedCapture ? 'Start saved' : 'Capture start',
                  _tracker.hasExtendedCapture
                      ? Icons.check_rounded
                      : Icons.straighten_rounded,
                  busy ? null : () => _capture(CalibrationPosition.extended),
                  outlined: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _controlButton(
                  _tracker.hasBentCapture ? 'Bend saved' : 'Capture bend',
                  _tracker.hasBentCapture
                      ? Icons.check_rounded
                      : Icons.compress_rounded,
                  busy || !_tracker.hasExtendedCapture
                      ? null
                      : () => _capture(CalibrationPosition.bent),
                  outlined: true,
                ),
              ),
            ],
          ),
          if (calibrated)
            TextButton(
              onPressed: busy
                  ? null
                  : () => _startCountdown(useCalibration: false),
              style: link,
              child: const Text('Use default settings'),
            ),
        ],
      ],
    );
  }

  Widget _buildControls() {
    final paused = _stage == _Stage.paused;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Row(
        children: [
          Expanded(
            child: _controlButton(
              paused ? 'Resume' : 'Pause',
              paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              () => _setPaused(!paused),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _controlButton(
              'Finish',
              Icons.stop_rounded,
              _finishing ? null : _finish,
              outlined: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _controlButton(
    String label,
    IconData icon,
    VoidCallback? onPressed, {
    bool outlined = false,
    Color color = AppColors.green,
  }) {
    final style = outlined
        ? OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.black.withValues(alpha: 0.55),
            side: const BorderSide(color: Colors.white70),
            padding: const EdgeInsets.symmetric(vertical: 12),
          )
        : ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 12),
          );
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w800),
    );
    return PressableScale(
      enabled: onPressed != null,
      child: outlined
          ? OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: text,
              style: style,
            )
          : ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: text,
              style: style,
            ),
    );
  }

  Widget _buildCountdownOverlay() {
    final remaining = _countdown ?? _countdownSeconds;
    return ColoredBox(
      color: Colors.black.withValues(alpha: .32),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth > 560 && box.maxWidth > 1.4 * box.maxHeight;
            return Align(
              alignment: wide ? Alignment.centerRight : Alignment.bottomCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 304),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xF0161914),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PopSwitcher(
                            value: remaining,
                            child: Text(
                              '$remaining',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.green,
                                fontSize: 64,
                                height: 1,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Get into position',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ExcludeSemantics(
                            child: LinearProgressIndicator(
                              value: remaining / _countdownSeconds,
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(4),
                              color: AppColors.green,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                          TextButton(
                            onPressed: _cancelCountdown,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white70,
                            ),
                            child: const Text('Cancel countdown'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
