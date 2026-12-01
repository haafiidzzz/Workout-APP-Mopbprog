import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/screens/notifications_screen.dart';
import 'package:pushup/services/notification_inbox.dart';
import 'package:pushup/utils/workout_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  NotificationInbox createInbox(String account) => NotificationInbox(
    accountId: account,
    plan: const WorkoutPlan(),
    now: () => DateTime(2026, 11, 30, 12),
    sessions: Stream.value([
      for (var day = 29; day >= 27; day--)
        {
          'timestamp': DateTime(2026, 11, day),
          'exerciseType': 'pullUp',
          'reps': 8,
        },
    ]),
  );

  testWidgets('bell opens the inbox and reminder opens the workout catalog', (
    tester,
  ) async {
    final inbox = createInbox('test');
    addTearDown(inbox.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NotificationBell(inbox: inbox)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Belum dibaca (4)'), findsOneWidget);
    expect(find.text('3 hari beruntun'), findsOneWidget);
    await tester.tap(find.text('Waktunya latihan!'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Your Workout'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Belum dibaca (3)'), findsOneWidget);

    await tester.tap(find.text('Belum dibaca (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Waktunya latihan!'), findsNothing);
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak ada notifikasi yang belum dibaca.'),
      findsOneWidget,
    );
  });

  testWidgets('tip opens, and read and dismiss states persist per account', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final inbox = createInbox('test');
    addTearDown(inbox.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(inbox: inbox)),
    );
    await tester.pumpAndSettle();

    final tip = find.text('Tips latihan');
    await tester.scrollUntilVisible(tip.hitTestable(), 160);
    await tester.pumpAndSettle();
    await tester.tap(tip.hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    final reopened = createInbox('test');
    addTearDown(reopened.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(inbox: reopened)),
    );
    await tester.pumpAndSettle();
    expect(reopened.isRead('tip/camera'), isTrue);

    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus semua'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada notifikasi.'), findsOneWidget);

    final restored = createInbox('test');
    addTearDown(restored.dispose);
    final other = createInbox('other');
    addTearDown(other.dispose);
    await tester.pumpAndSettle();
    expect(restored.items, isEmpty);
    expect(other.items, hasLength(4));
    expect(other.isRead('tip/camera'), isFalse);
  });
}
