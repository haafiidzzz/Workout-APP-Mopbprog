import 'dart:async';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/workout_session_screen.dart';
import 'package:pushup/services/pose/exercise_tracker.dart';
import 'package:pushup/services/pose/pose_estimator.dart';
import 'package:pushup/services/voice_coach.dart';

import 'support/workout_camera_stub.dart';

class _SilentEngine implements SpeechEngine {
  @override
  set onDone(void Function() callback) {}
  @override
  Future<bool> init(String language) async => false;
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
}

const _permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

/// permission_handler status indexes: 0 denied, 4 permanentlyDenied.
void _mockCameraPermission(FutureOr<int> status) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_permissions, (call) async {
        final result = await status;
        if (call.method == 'requestPermissions') {
          return {1: result}; // 1 = Permission.camera
        }
        return result;
      });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_permissions, null);
  });

  Future<void> open(
    WidgetTester tester, {
    Exercise exercise = Exercise.pushUp,
    Future<PoseEstimator> Function()? estimator,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => WorkoutSessionScreen(
                      exercise: exercise,
                      estimatorFactory:
                          estimator ??
                          () async => throw StateError('not used in this test'),
                      voiceCoach: VoiceCoach(engine: _SilentEngine()),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('can go back while the camera is starting', (tester) async {
    final permission = Completer<int>();
    _mockCameraPermission(permission.future);
    await open(tester);

    expect(find.text('Starting camera'), findsOneWidget);
    await tester.tap(find.text('Back to workouts'));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);

    permission.complete(0);
    await tester.pumpAndSettle();
    expect(find.text('Camera permission needed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('denied permission explains why and lets the user go back', (
    tester,
  ) async {
    _mockCameraPermission(0);
    await open(tester);

    expect(find.text('Camera permission needed'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Back to workouts'), findsOneWidget);

    await tester.tap(find.text('Back to workouts'));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('blocked permission offers system settings', (tester) async {
    _mockCameraPermission(4);
    await open(tester);

    expect(find.text('Camera access is turned off'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('pull-up locks the screen and camera preview to portrait', (
    tester,
  ) async {
    final oldCamera = CameraPlatform.instance;
    final camera = WorkoutCameraStub(
      orientation: DeviceOrientation.landscapeLeft,
    );
    CameraPlatform.instance = camera;
    addTearDown(() => CameraPlatform.instance = oldCamera);
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final orientations = <List<Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        orientations.add(call.arguments as List<Object?>);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    _mockCameraPermission(1);

    await open(
      tester,
      exercise: Exercise.pullUp,
      estimator: () async => WorkoutPoseStub(),
    );

    expect(orientations.last, ['DeviceOrientation.portraitUp']);
    expect(camera.lockedOrientation, DeviceOrientation.portraitUp);
    expect(
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio,
      .75,
    );
    expect(
      find.text('Show your arms and shoulders to the camera'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(orientations.last, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.portraitDown',
    ]);
  });

  testWidgets(
    'camera setup starts or cancels the countdown with calibration optional',
    (tester) async {
      final oldCamera = CameraPlatform.instance;
      CameraPlatform.instance = WorkoutCameraStub(
        orientation: DeviceOrientation.landscapeLeft,
      );
      addTearDown(() => CameraPlatform.instance = oldCamera);
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _mockCameraPermission(1);

      await open(tester, estimator: () async => WorkoutPoseStub());
      expect(find.text('Frame your body'), findsOneWidget);
      expect(find.text('Capture start'), findsNothing);

      await tester.ensureVisible(find.text('Calibrate form'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calibrate form').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Capture start'), findsOneWidget);
      await tester.ensureVisible(find.text('Hide calibration'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide calibration').hitTestable());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start workout'));
      await tester.pumpAndSettle();
      expect(find.text('10'), findsOneWidget);
      await tester.tap(find.text('Cancel countdown'));
      await tester.pumpAndSettle();
      expect(find.text('Start workout'), findsOneWidget);

      await tester.tap(find.text('Start workout'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Finish'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}
