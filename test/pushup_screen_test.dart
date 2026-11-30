import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/pushup_screen.dart';

void main() {
  testWidgets('offers push-up and pull-up workout modes', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    expect(find.text('Push-Up'), findsOneWidget);
    expect(find.text('Pull-Up'), findsOneWidget);
    expect(find.text('Sit Up'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);

    await tester.tap(find.text('Pull-Up'));
    await tester.pumpAndSettle();

    expect(find.text('Pull-Up Counter'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
    expect(
      tester.getRect(find.text('Start Camera')).bottom,
      lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio),
    );
    expect(
      find.textContaining('cannot verify chin-over-bar height'),
      findsOneWidget,
    );
    expect(find.textContaining('portrait mode'), findsOneWidget);
    expect(find.textContaining('Stand sideways to the camera'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Choose Your Workout'), findsOneWidget);
  });

  testWidgets('keeps Start Camera visible above the app navigation bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          extendBody: true,
          body: const PushupScreen(),
          bottomNavigationBar: Container(
            key: const Key('app-bottom-bar'),
            height: 100,
            color: Colors.black,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Push-Up'));
    await tester.pumpAndSettle();

    final startButton = tester.getRect(find.text('Start Camera'));
    final bottomBar = tester.getRect(find.byKey(const Key('app-bottom-bar')));
    expect(startButton.bottom, lessThan(bottomBar.top));
  });

  testWidgets('shows sit-up instructions before starting the camera', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await tester.tap(find.text('Sit Up'));
    await tester.pumpAndSettle();
    expect(find.text('Get Ready!'), findsOneWidget);
    expect(find.textContaining('Start lying down'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });

  testWidgets('shows plank instructions before starting the camera', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await tester.tap(find.text('Plank'));
    await tester.pumpAndSettle();
    expect(find.text('Get Ready!'), findsOneWidget);
    expect(find.textContaining('Hold a straight plank'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });

  testWidgets('shows squat instructions with portrait camera setup', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await tester.tap(find.text('Squat'));
    await tester.pumpAndSettle();

    expect(find.textContaining('portrait mode'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });
}
