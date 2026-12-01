import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/voice_coach.dart';

class _FakeEngine implements SpeechEngine {
  final spoken = <String>[];
  int stops = 0;
  bool available = true;
  void Function()? done;

  @override
  set onDone(void Function() callback) => done = callback;

  @override
  Future<bool> init(String language) async => available;

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async => stops++;

  void finish() => done?.call();
}

void main() {
  late _FakeEngine engine;
  late DateTime now;
  late VoiceCoach coach;

  setUp(() async {
    engine = _FakeEngine();
    now = DateTime(2026, 1, 1);
    coach = VoiceCoach(engine: engine, clock: () => now);
    await coach.init();
  });

  void advance(int ms) => now = now.add(Duration(milliseconds: ms));

  test('speaks a correction once and repeats it only after the cooldown', () {
    for (var i = 0; i < 20; i++) {
      coach.correction('keepBackStraight', 'Keep your back straight');
      advance(100);
    }
    expect(engine.spoken, ['Keep your back straight']);

    engine.finish();
    advance(6000);
    coach.correction('keepBackStraight', 'Keep your back straight');
    expect(engine.spoken.length, 2);
  });

  test('never stacks two corrections', () {
    coach.correction('a', 'First');
    coach.correction('b', 'Second');
    expect(engine.spoken, ['First']);
  });

  test('keeps a gap between messages', () {
    coach.correction('a', 'First');
    engine.finish();
    advance(500);
    coach.correction('b', 'Second');
    expect(engine.spoken, ['First']);
    advance(1200);
    coach.correction('b', 'Second');
    expect(engine.spoken, ['First', 'Second']);
  });

  test('a correction interrupts a rep count, and counts wait', () {
    coach.count(3);
    expect(engine.spoken, ['3']);
    coach.correction('a', 'Fix it');
    expect(engine.spoken, ['3', 'Fix it']);
    expect(engine.stops, 1);

    // The interrupted count's callback must not clear the correction.
    engine.finish();
    coach.count(4);
    expect(engine.spoken, ['3', 'Fix it']);
  });

  test('resolving the active correction stops it', () {
    coach.correction('a', 'Fix it');
    coach.resolved('a');
    expect(engine.stops, 1);
    coach.resolved('other');
    expect(engine.stops, 1);
  });

  test('mute and suspend silence speech; text still works elsewhere', () {
    coach.muted = true;
    coach.correction('a', 'Fix it');
    coach.count(1);
    expect(engine.spoken, isEmpty);

    coach.muted = false;
    coach.suspended = true;
    coach.correction('a', 'Fix it');
    expect(engine.spoken, isEmpty);

    coach.suspended = false;
    coach.correction('a', 'Fix it');
    expect(engine.spoken, ['Fix it']);
    coach.suspended = true;
    expect(engine.stops, 1);
  });

  test('stays silent when the language has no voice', () async {
    final silent = _FakeEngine()..available = false;
    final c = VoiceCoach(engine: silent, clock: () => now);
    await c.init();
    c.correction('a', 'Fix it');
    expect(c.isAvailable, isFalse);
    expect(silent.spoken, isEmpty);
  });

  test('recovers if the engine never reports completion', () {
    coach.correction('a', 'Fix it');
    advance(6000);
    coach.correction('b', 'Other');
    expect(engine.spoken, ['Fix it', 'Other']);
  });
}
