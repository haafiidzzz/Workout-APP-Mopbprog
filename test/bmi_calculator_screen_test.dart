import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/bmi_calculator_screen.dart';

void main() {
  testWidgets('saved measurements initialize BMI and update as controls move', (
    tester,
  ) async {
    (double, double)? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: BmiCalculatorScreen(
          initialWeight: 72,
          initialHeight: 170,
          onSave: (weight, height) async {
            saved = (weight, height);
            return true;
          },
        ),
      ),
    );

    expect(find.text('24.9'), findsOneWidget);
    expect(find.text('Normal'), findsOneWidget);

    await tester.tap(find.byTooltip('Increase weight'));
    await tester.pump();
    expect(find.text('25.1'), findsOneWidget);
    expect(find.text('Overweight'), findsOneWidget);

    await tester.tap(find.byTooltip('Increase height'));
    await tester.pump();
    expect(find.text('24.8'), findsOneWidget);
    expect(find.text('Normal'), findsOneWidget);
    expect(saved, isNull);

    final save = find.text('Save measurements');
    await tester.scrollUntilVisible(save, 120);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved, (72.5, 171.0));
    expect(find.text('Body measurements saved.'), findsOneWidget);
  });

  testWidgets('example and controls fit a narrow phone in both themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 770);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final theme in [ThemeData.dark(), ThemeData.light()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: BmiCalculatorScreen(
            key: ValueKey(theme.brightness),
            onSave: (_, _) async => false,
          ),
        ),
      );
      expect(find.text('Example BMI'), findsOneWidget);
      await tester.tap(find.byTooltip('About BMI'));
      await tester.pumpAndSettle();
      expect(find.text('About adult BMI'), findsOneWidget);
      await tester.tap(find.byTooltip('Hide BMI information'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Decrease weight'));
      await tester.pumpAndSettle();
      expect(find.text('64.5 kg'), findsOneWidget);
      expect(find.text('Your BMI'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
