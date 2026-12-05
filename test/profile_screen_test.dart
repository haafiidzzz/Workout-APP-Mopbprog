import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pushup/screens/profile_screen.dart';
import 'package:pushup/utils/theme_provider.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      publishableKey: 'sb_publishable_test',
    );
  });

  testWidgets('shows achievements as a menu item and opens its details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Achievements'), findsOneWidget);
    expect(find.text('Total Push Ups'), findsNothing);
    expect(find.text('Total Pull-ups'), findsNothing);
    expect(find.text('First Step'), findsNothing);

    await tester.ensureVisible(find.text('Achievements'));
    await tester.tap(find.text('Achievements'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('First Step'), findsOneWidget);
  });
}
