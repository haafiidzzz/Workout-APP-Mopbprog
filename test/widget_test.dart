import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pushup/main.dart';
import 'package:pushup/utils/theme_provider.dart';

void main() {
  testWidgets('builds the PushX app shell with its theme provider', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const MyApp(home: Scaffold(body: Text('PushX app shell'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PushX app shell'), findsOneWidget);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'PushX');
  });
}
