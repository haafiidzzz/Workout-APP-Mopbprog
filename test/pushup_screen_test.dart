import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/pushup_screen.dart';
import 'package:pushup/utils/exercise_demo_icon.dart';

void main() {
  Future<void> finishTransitions(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> openMovements(WidgetTester tester) async {
    await tester.tap(find.text('Movements'));
    await finishTransitions(tester);
  }

  Future<void> openMovementDetails(WidgetTester tester, String name) async {
    final card = find.text(name);
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
  }

  Future<void> chooseMovement(WidgetTester tester, String name) async {
    await openMovementDetails(tester, name);
    await finishTransitions(tester);
    final guide = find.text('Open workout guide');
    await tester.ensureVisible(guide);
    await tester.pump();
    await tester.tap(guide);
  }

  testWidgets('Back returns to the screen that opened the workout catalog', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const PushupScreen()),
              ),
              child: const Text('START'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('START'));
    await finishTransitions(tester);
    expect(find.text('Choose Your Workout'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await finishTransitions(tester);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('Choose Your Workout'), findsNothing);
  });

  testWidgets('searches and filters programs, then opens their movements', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));
    expect(find.text('Choose Your Workout'), findsOneWidget);
    expect(find.text('3 programs'), findsOneWidget);
    expect(find.text('FILTERS'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    expect(find.text('Quick picks'), findsNothing);
    expect(find.text('Train anywhere'), findsNothing);
    expect(find.text('Bar required'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, '1–2 movements'));
    await finishTransitions(tester);
    expect(find.text('2 programs'), findsOneWidget);
    expect(find.text('Full Body Burn'), findsNothing);

    final search = find.byType(TextField);
    await tester.enterText(search, 'knee push up');
    await finishTransitions(tester);
    expect(find.text('1 program'), findsOneWidget);

    final program = find.text('Upper Body Power');
    await tester.ensureVisible(program);
    await tester.pump();
    await tester.tap(program);
    await finishTransitions(tester);
    expect(find.text('No equipment'), findsOneWidget);

    await tester.tap(find.text('Open first movement'));
    await finishTransitions(tester);
    expect(find.text('Push-Up'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    final next = find.byTooltip('Next movement');
    await tester.ensureVisible(next);
    await tester.pump();
    await tester.tap(next);
    await finishTransitions(tester);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
    expect(find.byTooltip('Next movement'), findsNothing);

    await tester.binding.handlePopRoute();
    await finishTransitions(tester);
    expect(find.text('Upper Body Power'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await finishTransitions(tester);
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await finishTransitions(tester);
    expect(tester.widget<TextField>(search).controller?.text, 'knee push up');
    expect(find.text('1 program'), findsOneWidget);
  });

  testWidgets('movement tab filters the library by body area', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));
    await openMovements(tester);
    final legs = find.widgetWithText(ChoiceChip, 'Legs');
    await tester.ensureVisible(legs);
    await tester.pump();
    await tester.tap(legs);
    await finishTransitions(tester);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Glute Bridge'), findsOneWidget);
    expect(find.text('Push-Up'), findsNothing);
  });

  testWidgets(
    'movement cards animate and new exercises open the camera guide',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PushupScreen()));
      await tester.tap(find.text('Movements'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('3 programs · 10 movements'), findsOneWidget);
      final previews = find.byType(ExerciseDemoIcon);
      final initial = tester
          .widget<ExerciseDemoIcon>(previews.first)
          .animation
          .value;
      await tester.pump(const Duration(milliseconds: 700));
      expect(
        tester.widget<ExerciseDemoIcon>(previews.first).animation.value,
        greaterThan(initial),
      );

      await chooseMovement(tester, 'Jumping Jack');
      await finishTransitions(tester);
      expect(find.text('Jumping Jack'), findsOneWidget);
      expect(find.text('Start Camera'), findsOneWidget);
    },
  );

  testWidgets('movement detail loops and links to its related program', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));
    await openMovements(tester);
    final cards = find.byType(ExerciseDemoIcon);
    final catalog = tester.widget<ExerciseDemoIcon>(cards.first).animation;
    final initial = catalog.value;
    await tester.pump(const Duration(milliseconds: 7550));
    expect(catalog.value, isNot(initial));
    expect(catalog.value, inOpenClosedRange(0.0, 1.0));

    await openMovementDetails(tester, 'Push-Up');
    await finishTransitions(tester);
    final sheet = find.byType(BottomSheet);
    Finder inSheet(Finder matching) =>
        find.descendant(of: sheet, matching: matching);
    expect(inSheet(find.text('Push-Up')), findsOneWidget);
    expect(inSheet(find.text('IN 2 PROGRAMS')), findsOneWidget);
    expect(
      inSheet(find.text('Start with your hands below your shoulders.')),
      findsOneWidget,
    );
    final figure = tester.widget<ExerciseDemoIcon>(inSheet(cards)).animation;
    final original = figure.value;
    final pausedCatalog = catalog.value;
    await tester.pump(const Duration(milliseconds: 7900));
    expect(figure.value, isNot(original));
    expect(figure.value, inOpenClosedRange(0.0, 1.0));
    expect(catalog.value, pausedCatalog);

    final program = inSheet(find.text('Full Body Burn'));
    await tester.ensureVisible(program);
    await tester.pump();
    await tester.tap(program);
    await finishTransitions(tester);
    expect(sheet, findsNothing);
    expect(find.text('Open first movement'), findsOneWidget);
  });

  testWidgets(
    'offers Pull-Up and equipment-free movements with camera guides',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PushupScreen()));
      await openMovements(tester);
      final search = find.byType(TextField);

      await tester.enterText(search, 'Biceps Curl');
      await finishTransitions(tester);
      expect(find.text('No movements match your search.'), findsOneWidget);

      for (final (name, instruction) in [
        ('Knee Push-Up', 'Keep your knees down'),
        ('Pull-Up', 'Set up a pull-up bar'),
        ('Split Squat', 'Set your stance'),
        ('Standing Knee Raise', 'Lift the nearer knee'),
      ]) {
        await tester.enterText(search, name.substring(0, name.length - 1));
        await finishTransitions(tester);
        await chooseMovement(tester, name);
        await finishTransitions(tester);
        expect(find.text(name), findsOneWidget);
        expect(find.text('Start Camera'), findsOneWidget);
        expect(find.text(instruction), findsOneWidget);
        await tester.tap(find.byTooltip('Back'));
        await finishTransitions(tester);
      }
      expect(find.text('Choose Your Workout'), findsOneWidget);
    },
  );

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
    await openMovements(tester);
    await chooseMovement(tester, 'Push-Up');
    await finishTransitions(tester);

    final startButton = tester.getRect(find.text('Start Camera'));
    final bottomBar = tester.getRect(find.byKey(const Key('app-bottom-bar')));
    expect(startButton.bottom, lessThan(bottomBar.top));
  });

  testWidgets('loops, pauses, resumes and advances the workout guide demo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await openMovements(tester);
    await chooseMovement(tester, 'Push-Up');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final timeline = find.byType(LinearProgressIndicator);
    final initialProgress = tester
        .widget<LinearProgressIndicator>(timeline)
        .value!;
    expect(initialProgress, lessThan(1));

    await tester.tap(find.byTooltip('Pause demo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<LinearProgressIndicator>(timeline).value,
      initialProgress,
    );

    await tester.tap(find.byTooltip('Play demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 8150));
    expect(find.byTooltip('Pause demo'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(timeline).value,
      isNot(initialProgress),
    );

    await tester.tap(find.byTooltip('Next movement'));
    await finishTransitions(tester);
    expect(find.text('Knee Push-Up'), findsOneWidget);
    expect(find.text('2/10'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });

  testWidgets('shows sit-up instructions before starting the camera', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await openMovements(tester);
    await chooseMovement(tester, 'Sit Up');
    await finishTransitions(tester);
    expect(find.text('Camera setup'), findsOneWidget);
    expect(find.textContaining('Start lying down'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });

  testWidgets('shows plank instructions before starting the camera', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await openMovements(tester);
    await chooseMovement(tester, 'Plank');
    await finishTransitions(tester);
    expect(find.text('Camera setup'), findsOneWidget);
    expect(find.textContaining('Hold a straight plank'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });

  testWidgets('shows squat instructions with portrait camera setup', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PushupScreen()));

    await openMovements(tester);
    await chooseMovement(tester, 'Squat');
    await finishTransitions(tester);

    expect(find.textContaining('portrait mode'), findsOneWidget);
    expect(find.text('Start Camera'), findsOneWidget);
  });
}
