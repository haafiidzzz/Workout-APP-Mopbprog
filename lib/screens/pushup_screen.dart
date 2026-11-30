import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:stts/stts.dart';
import '../services/app_database.dart';
import '../services/pose_detector_service.dart';
import '../utils/pose_painter.dart';
import '../utils/app_colors.dart';
import 'workout_tracker_screen.dart';

enum WorkoutType { pushUp, pullUp, sitUp, squat, plank }

extension on WorkoutType {
  String get title => switch (this) {
    WorkoutType.pushUp => 'Push-Up',
    WorkoutType.pullUp => 'Pull-Up',
    WorkoutType.sitUp => 'Sit Up',
    WorkoutType.squat => 'Squat',
    WorkoutType.plank => 'Plank',
  };

  String get description => switch (this) {
    WorkoutType.pushUp => 'Count push-ups with camera pose detection.',
    WorkoutType.pullUp => 'Count pull-ups from your arm movement.',
    WorkoutType.sitUp => 'Count sit-up reps automatically with the camera.',
    WorkoutType.squat => 'Count squat reps automatically with the camera.',
    WorkoutType.plank => 'Track your plank hold time with pose detection.',
  };

  String get countLabel => switch (this) {
    WorkoutType.pullUp => 'Pull-ups',
    WorkoutType.sitUp => 'Sit-ups',
    WorkoutType.squat => 'Squats',
    WorkoutType.plank => 'Seconds',
    WorkoutType.pushUp => 'Push-ups',
  };

  bool get usesCamera =>
      this == WorkoutType.pushUp || this == WorkoutType.pullUp;
}

class PushupScreen extends StatefulWidget {
  const PushupScreen({super.key, this.initialWorkout});

  final WorkoutType? initialWorkout;

  @override
  State<PushupScreen> createState() => _PushupScreenState();
}

class _PushupScreenState extends State<PushupScreen> {
  WorkoutType? _selectedWorkout;

  @override
  void initState() {
    super.initState();
    _selectedWorkout = widget.initialWorkout;
  }

  @override
  Widget build(BuildContext context) {
    final workout = _selectedWorkout;
    if (workout == null) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Choose Your Workout',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select an exercise to track reps or hold time.',
                style: TextStyle(color: AppColors.secondaryText(context)),
              ),
              const SizedBox(height: 24),
              for (final type in WorkoutType.values) ...[
                _WorkoutChoiceCard(
                  type: type,
                  onTap: () {
                    setState(() => _selectedWorkout = type);
                  },
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      );
    }

    return PushupInstructionScreen(
      workoutType: workout,
      onBack: () => setState(() => _selectedWorkout = null),
      onStart: () {
        if (workout.usesCamera) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PushupCameraScreen(
                workoutType: workout,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => WorkoutTrackerScreen(
                exerciseType: workout.name,
                title: workout.title,
                isPlank: workout == WorkoutType.plank,
              ),
            ),
          );
        }
      },
    );
  }
}

class _WorkoutChoiceCard extends StatelessWidget {
  const _WorkoutChoiceCard({required this.type, required this.onTap});

  final WorkoutType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              const Icon(Icons.fitness_center_rounded, color: AppColors.green),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.title,
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      type.description,
                      style: TextStyle(color: AppColors.secondaryText(context)),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 18,
                color: AppColors.secondaryText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== INSTRUCTION SCREEN ====================
class PushupInstructionScreen extends StatelessWidget {
  final WorkoutType workoutType;
  final VoidCallback onBack;
  final VoidCallback onStart;

  const PushupInstructionScreen({
    super.key,
    required this.workoutType,
    required this.onBack,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final instructions = switch (workoutType) {
      WorkoutType.pushUp => const [
        (
          'Position your phone',
          'Place it 2-3 meters away in landscape mode, to your side.',
        ),
        (
          'Show your full body',
          'Keep shoulders, elbows, hips, knees, and feet in frame.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
        (
          'Keep your body straight',
          'Lower your chest, then push back up with control.',
        ),
      ],
      WorkoutType.pullUp => const [
        (
          'Position your phone',
          'Keep the phone upright in portrait mode, 2-3 meters away.',
        ),
        (
          'Stand sideways to the camera',
          'Keep your shoulders, elbows, wrists, and the bar area visible.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
        (
          'Start from a full hang',
          'This estimates arm motion and cannot verify chin-over-bar height.',
        ),
      ],
      WorkoutType.sitUp => const [
        (
          'Position your phone',
          'Place it 2-3 meters away in landscape mode, to your side.',
        ),
        (
          'Show your full body',
          'Keep shoulders, hips, knees, and feet in frame.',
        ),
        (
          'Start lying down',
          'Keep your torso and knees visible throughout each sit-up.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
      WorkoutType.squat => const [
        (
          'Position your phone',
          'Keep the phone upright in portrait mode, 2-3 meters away.',
        ),
        (
          'Stand sideways',
          'Keep your head, hips, knees, and ankles in the camera frame.',
        ),
        (
          'Squat with control',
          'Bend your knees, then return to a fully standing position.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
      WorkoutType.plank => const [
        (
          'Position your phone',
          'Place it in landscape mode where your full body is visible.',
        ),
        (
          'Turn sideways',
          'Keep your shoulders, hips, knees, and ankles in frame.',
        ),
        (
          'Hold a straight plank',
          'Keep your body aligned; time counts while your form is detected.',
        ),
        (
          'Use good lighting',
          'Choose a bright area so your joints are easy to detect.',
        ),
      ],
    };

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Header
              Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: AppColors.primaryText(context),
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    '${workoutType.title} Counter',
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Illustration
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.fitness_center_rounded,
                      size: 80,
                      color: AppColors.green,
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    'Get Ready!',
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Follow these steps for best results',
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 16,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Instructions
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.cardBorder(context),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📋 Instructions',
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    for (
                      var index = 0;
                      index < instructions.length;
                      index++
                    ) ...[
                      _buildInstruction(
                        context,
                        '${index + 1}',
                        instructions[index].$1,
                        instructions[index].$2,
                      ),
                      if (index < instructions.length - 1)
                        const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.camera_alt_rounded, size: 24),
              label: const Text(
                'Start Camera',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstruction(
    BuildContext context,
    String number,
    String title,
    String description,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: AppColors.green,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ==================== CAMERA SCREEN ====================
class PushupCameraScreen extends StatefulWidget {
  final WorkoutType workoutType;
  final VoidCallback onBack;

  const PushupCameraScreen({
    super.key,
    required this.workoutType,
    required this.onBack,
  });

  @override
  State<PushupCameraScreen> createState() => _PushupCameraScreenState();
}

class _PushupCameraScreenState extends State<PushupCameraScreen> {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isDetecting = false;
  bool _isCameraInitialized = false;

  late final PoseDetectorService _poseDetectorService = PoseDetectorService(
    isPullUp: _isPullUp,
  );
  final Tts _flutterTts = Tts();

  // ✅ FPS Throttling - Batasi ke 10 FPS untuk MLKit
  int _lastProcessTime = 0;

  Pose? _currentPose;
  PushUpStatus _previousStatus = PushUpStatus.notDetected;

  int _repCount = 0;
  bool _isGoodForm = true;
  late String _feedbackMessage;
  bool _isWorkoutStarted = false;
  int? _countdownSeconds;
  bool _isCapturingCalibration = false;
  bool _hasExtendedCapture = false;
  bool _hasBentCapture = false;
  String _calibrationMessage =
      'Capture your straight and bent arm positions to personalize counting.';
  Timer? _calibrationTimer;
  Timer? _countdownTimer;

  bool get _isPullUp => widget.workoutType == WorkoutType.pullUp;
  String get _exerciseName => widget.workoutType.title;
  String get _countLabel => widget.workoutType.countLabel;
  String get _initialFeedback => _isPullUp
      ? 'Position yourself under the bar'
      : 'Position yourself for push-up';

  // Timer variables
  Timer? _sessionTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _feedbackMessage = _initialFeedback;
    SystemChrome.setPreferredOrientations(
      _isPullUp
          ? [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    _initializeTts();
    _initializeCamera();
  }

  Future<void> _initializeTts() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setRate(0.5); // Kecepatan bicara (0.5 = lebih lambat)
    await _flutterTts.setVolume(1.0); // Volume maksimal
    await _flutterTts.setPitch(1.0); // Pitch normal
  }

  Future<void> _speak(String text) async {
    await _flutterTts.start(
      text,
      options: const TtsOptions(mode: TtsQueueMode.flush),
    );
  }

  void _startSessionTimer() {
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  void _captureCalibrationPosition(CalibrationPosition position) {
    if (_isCapturingCalibration || _isWorkoutStarted) return;

    _poseDetectorService.startCalibrationCapture(position);
    setState(() {
      _isCapturingCalibration = true;
      if (position == CalibrationPosition.extended) {
        _hasExtendedCapture = false;
      } else {
        _hasBentCapture = false;
      }
      _calibrationMessage = position == CalibrationPosition.extended
          ? 'Hold your arms straight and stay still for 2 seconds...'
          : 'Hold your elbows bent and stay still for 2 seconds...';
    });

    _calibrationTimer?.cancel();
    _calibrationTimer = Timer(const Duration(seconds: 2), () {
      final samples = _poseDetectorService.finishCalibrationCapture();
      if (!mounted) return;

      setState(() {
        _isCapturingCalibration = false;
        if (samples < 5) {
          _calibrationMessage =
              'Arm not detected clearly. Reposition and capture again.';
          return;
        }

        if (position == CalibrationPosition.extended) {
          _hasExtendedCapture = true;
          _calibrationMessage =
              'Straight position saved. Now capture the bent position.';
        } else {
          _hasBentCapture = true;
          _calibrationMessage =
              'Bent position saved. Apply calibration to start.';
        }
      });
    });
  }

  void _startWorkout({required bool useCalibration}) {
    if (_isCapturingCalibration || _countdownSeconds != null) return;

    if (useCalibration && !_poseDetectorService.applyCalibration()) {
      setState(() {
        _hasBentCapture = false;
        _calibrationMessage =
            'Positions are too similar. Capture a straighter and more bent position.';
      });
      return;
    }

    if (!useCalibration) _poseDetectorService.clearCalibration();
    _poseDetectorService.resetRepTracking();
    setState(() {
      _isWorkoutStarted = false;
      _countdownSeconds = 10;
      _previousStatus = PushUpStatus.notDetected;
      _feedbackMessage = 'Get ready! Counting starts after the countdown.';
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
        _poseDetectorService.resetRepTracking();
        setState(() {
          _countdownSeconds = null;
          _isWorkoutStarted = true;
          _previousStatus = PushUpStatus.notDetected;
          _feedbackMessage = _initialFeedback;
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
      _isWorkoutStarted = false;
    });
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes}m ${remainingSeconds}s';
  }

  Future<void> _finishSession() async {
    if (!_isWorkoutStarted) return;
    try {
      _sessionTimer?.cancel();
      await _flutterTts.stop();

      final user = AppDatabase.currentUser;
      if (user == null) return;

      final duration = _formatDuration(_elapsedSeconds);
      await AppDatabase.saveWorkoutSession(
        userId: user.id,
        exerciseType: _isPullUp ? 'pullUp' : 'pushUp',
        pushUps: _isPullUp ? 0 : _repCount,
        pullUps: _isPullUp ? _repCount : 0,
        duration: duration,
        durationSeconds: _elapsedSeconds,
      );

      // Show congratulations modal
      if (!mounted) return;
      _showCongratulationsModal(duration);
    } catch (e) {
      debugPrint('Error finishing session: $e');
    }
  }

  void _showCongratulationsModal(String duration) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Trophy Icon
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  size: 36,
                  color: Color(0xFFFFD700),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                'Awesome! 🎉',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),

              // Message
              Text(
                'Kamu hebat sudah olahraga hari ini!',
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // Stats Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.green.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_repCount',
                          style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _countLabel,
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      color: AppColors.cardBorder(context),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          duration,
                          style: const TextStyle(
                            color: AppColors.green,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Duration',
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Back to Home Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context); // Close modal
                    Navigator.pop(context); // Go back to home
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Back to Home',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _initializeCamera() async {
    try {
      final status = await Permission.camera.request();
      if (!mounted) return;
      if (!status.isGranted) {
        setState(() => _feedbackMessage = 'Camera permission denied');
        return;
      }

      _cameras = await availableCameras();
      if (!mounted) return;
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() => _feedbackMessage = 'No camera found');
        return;
      }

      final camera = _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => throw StateError('No front camera was found.'),
      );

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      _cameraController = controller;
      await controller.initialize();
      if (!mounted) return;

      setState(() => _isCameraInitialized = true);
      await controller.startImageStream(_processCameraImage);
    } catch (error) {
      if (!mounted) return;
      setState(() => _feedbackMessage = 'Unable to start camera: $error');
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    final controller = _cameraController;
    if (!mounted || controller == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastProcessTime < 100) return;
    _lastProcessTime = now;

    if (_isDetecting) return;
    _isDetecting = true;

    try {
      final pose = await _poseDetectorService.detectPose(
        image,
        controller.description,
        controller.value.deviceOrientation,
      );
      if (!mounted) return;

      if (pose == null) {
        if (_currentPose != null) {
          PosePainter.clearSmoothingBuffer(); // Clear smoothing when pose lost
          setState(() {
            _currentPose = null;
            _previousStatus = PushUpStatus.notDetected;
            _feedbackMessage = _isPullUp
                ? 'Show your upper body from the side'
                : 'Show your full body from the side';
          });
        }
        return;
      }

      final status = _poseDetectorService.getStabilizedStatus();
      setState(() {
        _currentPose = pose;
        if (!_isWorkoutStarted) return;

        if (_previousStatus == PushUpStatus.down &&
            status == PushUpStatus.up &&
            _poseDetectorService.canCount()) {
          _repCount++;
          _saveRep();
          _isGoodForm = true;
          _feedbackMessage = 'Good! Count: $_repCount';
          _speak(_repCount.toString());
        } else {
          switch (status) {
            case PushUpStatus.wrongForm:
              _isGoodForm = false;
              _feedbackMessage = _isPullUp
                  ? 'Keep your body steady!'
                  : 'Keep your body straight!';
              break;
            case PushUpStatus.up:
              _isGoodForm = true;
              _feedbackMessage = _isPullUp
                  ? 'Full hang - pull yourself up!'
                  : 'Arms extended - go down!';
              break;
            case PushUpStatus.down:
              _isGoodForm = true;
              _feedbackMessage = _isPullUp
                  ? 'Pull up - lower with control!'
                  : 'Good depth - push up!';
              break;
            case PushUpStatus.inProgress:
              _isGoodForm = true;
              _feedbackMessage = 'Keep going!';
              break;
            case PushUpStatus.notDetected:
              _feedbackMessage = _isPullUp
                  ? 'Show your upper body from the side'
                  : 'Show your full body from the side';
              break;
          }
        }
        _previousStatus = status;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _feedbackMessage = 'Pose detection failed: $error');
      }
    } finally {
      _isDetecting = false;
    }
  }

  Future<void> _saveRep() async {
    try {
      final user = AppDatabase.currentUser;
      if (user == null) return;
      await AppDatabase.incrementExerciseTotal(pullUp: _isPullUp);
    } catch (e) {
      debugPrint('Error saving workout rep: $e');
    }
  }

  @override
  void dispose() {
    // Reset orientation back to portrait when leaving camera screen
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _sessionTimer?.cancel();
    _countdownTimer?.cancel();
    _calibrationTimer?.cancel();
    _cameraController?.dispose();
    _poseDetectorService.dispose();
    unawaited(_flutterTts.dispose());
    super.dispose();
  }

  Widget _buildCalibrationPanel() {
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.green, width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Calibrate ${_exerciseName.toLowerCase()} range',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _calibrationMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                          child: Text(
                            _hasExtendedCapture
                                ? '✓ Straight captured'
                                : '1. Capture straight',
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
                          child: Text(
                            _hasBentCapture
                                ? '✓ Bent captured'
                                : '2. Capture bent',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (_hasExtendedCapture && _hasBentCapture) ...[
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
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    final previewSize = controller?.value.previewSize;
    final isPortrait = _isPullUp;
    final previewAspectRatio = controller == null
        ? 1.0
        : isPortrait
        ? 1 / controller.value.aspectRatio
        : controller.value.aspectRatio;

    return Scaffold(
      backgroundColor: Colors.black,
      body: _isCameraInitialized && controller != null
          ? Stack(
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
                          imageSize: Size(
                            isPortrait ? previewSize.height : previewSize.width,
                            isPortrait ? previewSize.width : previewSize.height,
                          ),
                          isGoodForm: _isGoodForm,
                          isFrontCamera:
                              controller.description.lensDirection ==
                              CameraLensDirection.front,
                        ),
                      ),
                    ),
                  ),

                // Top Bar with Counter (Horizontal Layout)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Back Button
                          IconButton(
                            onPressed: widget.onBack,
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),

                          // Title & Timer
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$_exerciseName Counter',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.timer_rounded,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _formatDuration(_elapsedSeconds),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // Counter Display & Finish Button
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Counter Display (Compact)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _isGoodForm
                                      ? Colors.green.withValues(alpha: 0.9)
                                      : Colors.red.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          (_isGoodForm
                                                  ? Colors.green
                                                  : Colors.red)
                                              .withValues(alpha: 0.5),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'COUNT: ',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    Text(
                                      '$_repCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                        height: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 12),

                              // Finish Button
                              ElevatedButton.icon(
                                onPressed: _isWorkoutStarted
                                    ? _finishSession
                                    : null,
                                icon: const Icon(
                                  Icons.stop_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Finish',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.withValues(
                                    alpha: 0.9,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  elevation: 0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (!_isWorkoutStarted && _countdownSeconds == null)
                  _buildCalibrationPanel(),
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

                // Feedback Message (Compact)
                if (_isWorkoutStarted)
                  Positioned(
                    bottom: 80,
                    left: 16,
                    right: 16,
                    child: SafeArea(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _isGoodForm ? Colors.green : Colors.red,
                              width: 2,
                            ),
                          ),
                          child: Text(
                            _feedbackMessage,
                            style: TextStyle(
                              color: _isGoodForm ? Colors.green : Colors.red,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Reset Button (Compact)
                if (_isWorkoutStarted)
                  Positioned(
                    bottom: 16,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Center(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _repCount = 0;
                              _feedbackMessage = 'Counter reset! Start again';
                              _poseDetectorService.resetRepTracking();
                              _previousStatus = PushUpStatus.notDetected;
                            });
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text(
                            'Reset',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            )
          : const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}
