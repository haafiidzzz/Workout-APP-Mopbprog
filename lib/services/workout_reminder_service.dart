import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class WorkoutReminderService {
  WorkoutReminderService._();

  static final WorkoutReminderService instance = WorkoutReminderService._();
  static const int _notificationId = 1001;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  Future<void> _initialize() async {
    if (_isInitialized) return;

    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));

    await _notifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _isInitialized = true;
  }

  Future<bool> requestPermission() async {
    await _initialize();
    final androidNotifications = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await androidNotifications?.requestNotificationsPermission() ??
        false;
  }

  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    await _initialize();

    final now = timezone.TZDateTime.now(timezone.local);
    var scheduledTime = timezone.TZDateTime(
      timezone.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduledTime.isAfter(now)) {
      scheduledTime = timezone.TZDateTime(
        timezone.local,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }

    await _notifications.zonedSchedule(
      _notificationId,
      'Time to work out!',
      'Take a moment for today’s workout.',
      scheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'workout_reminder',
          'Workout reminders',
          channelDescription: 'Daily reminders to complete a workout.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyReminder() async {
    await _initialize();
    await _notifications.cancel(_notificationId);
  }
}
