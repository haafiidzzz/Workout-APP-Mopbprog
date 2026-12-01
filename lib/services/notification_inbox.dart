import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/workout_plan.dart';
import '../utils/workout_session_summary.dart';

enum WorkoutNoticeKind { reminder, streak, completed, tip }

typedef WorkoutNotice = ({
  String id,
  WorkoutNoticeKind kind,
  String title,
  String message,
  DateTime? date,
});

class NotificationInbox extends ChangeNotifier {
  NotificationInbox({
    required String accountId,
    required WorkoutPlan plan,
    required Stream<List<Map<String, dynamic>>> sessions,
    DateTime Function()? now,
  }) : _key = 'pushx.inbox.$accountId',
       _plan = plan,
       _now = now ?? DateTime.now {
    _subscription = sessions.listen((rows) {
      _sessions = rows.map(WorkoutSessionSummary.fromMap).toList();
      notifyListeners();
    }, onError: (Object _) {});
    _restored = _restore();
  }

  final String _key;
  final DateTime Function() _now;
  WorkoutPlan _plan;
  late final StreamSubscription<List<Map<String, dynamic>>> _subscription;
  late final Future<void> _restored;
  SharedPreferences? _prefs;
  final Set<String> _read = {};
  final Set<String> _dismissed = {};
  List<WorkoutSessionSummary> _sessions = [];
  bool _loaded = false;
  bool _disposed = false;

  bool get loaded => _loaded;
  DateTime get currentTime => _now();
  bool isRead(String id) => _read.contains(id);
  int get unread => items.where((item) => !isRead(item.id)).length;

  void updatePlan(WorkoutPlan plan) {
    _plan = plan;
    notifyListeners();
  }

  List<WorkoutNotice> get items {
    if (!_loaded) return const [];
    final now = currentTime;
    final today = _day(now);
    final sessions = _sessions.where(
      (s) => s.timestamp != null && !s.timestamp!.isAfter(now),
    );
    final latest = sessions.firstOrNull;
    final lastTime = latest?.timestamp?.toLocal();
    final trainingDays = {
      for (final session in sessions) _day(session.timestamp!.toLocal()),
    };
    final clock = _plan.time.clock.split(':');
    final plannedAt = DateTime(
      now.year,
      now.month,
      now.day,
      int.parse(clock[0]),
      int.parse(clock[1]),
    );
    final reminder =
        _plan.trainingDays.contains(now.weekday - 1) &&
        !now.isBefore(plannedAt) &&
        !trainingDays.contains(today);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    var streak = 0;
    if (lastTime != null && !_day(lastTime).isBefore(yesterday)) {
      var day = _day(lastTime);
      while (trainingDays.contains(day)) {
        streak++;
        day = DateTime(day.year, day.month, day.day - 1);
      }
    }
    return <WorkoutNotice>[
      if (reminder)
        (
          id: 'reminder/${today.toIso8601String()}',
          kind: WorkoutNoticeKind.reminder,
          title: 'Waktunya latihan!',
          message: 'Hari ini ada jadwal latihan. Pilih gerakan untuk mulai.',
          date: plannedAt,
        ),
      if (streak >= 3)
        (
          id: 'streak/${_day(lastTime!).toIso8601String()}',
          kind: WorkoutNoticeKind.streak,
          title: '$streak hari beruntun',
          message: 'Pertahankan rutinitasmu hari ini.',
          date: lastTime,
        ),
      if (latest != null && lastTime != null)
        (
          id: 'session/${lastTime.toIso8601String()}',
          kind: WorkoutNoticeKind.completed,
          title: 'Latihan tersimpan',
          message:
              '${latest.label} · ${latest.resultText}. Ketuk untuk lihat riwayat.',
          date: lastTime,
        ),
      (
        id: 'tip/camera',
        kind: WorkoutNoticeKind.tip,
        title: 'Tips latihan',
        message:
            'Gunakan pencahayaan yang cukup dan pastikan tubuh terlihat jelas di kamera.',
        date: null,
      ),
    ].where((item) => !_dismissed.contains(item.id)).toList();
  }

  static DateTime _day(DateTime time) =>
      DateTime(time.year, time.month, time.day);

  Future<void> _restore() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      for (final value in prefs.getStringList(_key) ?? const <String>[]) {
        if (value.startsWith('r:')) _read.add(value.substring(2));
        if (value.startsWith('d:')) _dismissed.add(value.substring(2));
      }
    } catch (error) {
      debugPrint('Could not load notification state: $error');
    } finally {
      _loaded = true;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> markRead(Iterable<String> ids) => _save(() => _read.addAll(ids));

  Future<void> dismiss(Iterable<String> ids) => _save(() {
    _dismissed.addAll(ids);
    _read.removeAll(ids);
  });

  Future<void> _save(VoidCallback update) async {
    await _restored;
    if (_disposed) return;
    update();
    notifyListeners();
    try {
      await _prefs?.setStringList(_key, [
        for (final id in _read) 'r:$id',
        for (final id in _dismissed) 'd:$id',
      ]);
    } catch (error) {
      debugPrint('Could not save notification state: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
