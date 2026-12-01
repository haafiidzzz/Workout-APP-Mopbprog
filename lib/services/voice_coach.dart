import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// Minimal text-to-speech interface so the coach can be tested without TTS.
abstract class SpeechEngine {
  /// Prepares the engine; returns false when the language has no voice.
  Future<bool> init(String language);
  Future<void> speak(String text);
  Future<void> stop();

  /// Called when an utterance finishes, is cancelled, or fails.
  set onDone(void Function() callback);
}

class FlutterTtsSpeechEngine implements SpeechEngine {
  final FlutterTts _tts = FlutterTts();
  void Function()? _onDone;

  @override
  set onDone(void Function() callback) => _onDone = callback;

  @override
  Future<bool> init(String language) async {
    try {
      final available = await _tts.isLanguageAvailable(language);
      if (available == false) return false;
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
      _tts.setCompletionHandler(() => _onDone?.call());
      _tts.setCancelHandler(() => _onDone?.call());
      _tts.setErrorHandler((_) => _onDone?.call());
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> stop() => _tts.stop();
}

enum _Utterance { correction, count }

/// Speaks posture corrections and rep counts without piling messages up.
///
/// - A correction is spoken once it is reported; the same correction is not
///   repeated within [repeatCooldown], and nothing is spoken within
///   [minGap] of the previous message.
/// - Corrections take priority: they interrupt a rep count, and counts are
///   skipped while a correction is playing or was just spoken.
/// - When the user fixes the fault, a correction still being spoken is cut.
/// - Muting, pausing, finishing or leaving stops audio; the on-screen text and
///   counter keep working because they never depend on speech.
class VoiceCoach {
  VoiceCoach({
    SpeechEngine? engine,
    this.language = 'en-US',
    DateTime Function()? clock,
    this.repeatCooldown = const Duration(seconds: 6),
    this.minGap = const Duration(milliseconds: 1500),
  }) : _engine = engine ?? FlutterTtsSpeechEngine(),
       _now = clock ?? DateTime.now {
    _engine.onDone = _handleDone;
  }

  final SpeechEngine _engine;
  final DateTime Function() _now;
  final String language;
  final Duration repeatCooldown;
  final Duration minGap;

  bool _ready = false;
  bool _available = true;
  bool _muted = false;
  bool _suspended = false;

  _Utterance? _speaking;
  String? _speakingKey;
  DateTime? _lastSpokeAt;

  /// Completion callbacks that arrive right after an interruption belong to
  /// the interrupted utterance, not the new one.
  DateTime? _ignoreDoneUntil;

  /// Upper bound for one short cue, in case the engine never reports done.
  static const _maxUtterance = Duration(seconds: 5);
  final Map<String, DateTime> _lastByKey = {};

  /// False when the device has no voice for [language]; text still shows.
  bool get isAvailable => _available;
  bool get isMuted => _muted;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    _available = await _engine.init(language);
  }

  set muted(bool value) {
    if (_muted == value) return;
    _muted = value;
    if (value) _silence();
  }

  /// Pauses speech (session paused, countdown, leaving the screen).
  set suspended(bool value) {
    if (_suspended == value) return;
    _suspended = value;
    if (value) _silence();
  }

  bool get _canSpeak => _available && !_muted && !_suspended;

  /// Clears a stale speaking state if the engine never reported completion.
  void _expireStale(DateTime now) {
    final since = _lastSpokeAt;
    if (_speaking != null &&
        since != null &&
        now.difference(since) > _maxUtterance) {
      _speaking = null;
      _speakingKey = null;
    }
  }

  /// Reports the currently active correction ([key] identifies its kind).
  /// Call every frame while it is active; the coach decides when to talk.
  void correction(String key, String text) {
    if (!_canSpeak) return;
    final now = _now();
    _expireStale(now);
    if (_speaking == _Utterance.correction) return; // never stack
    final last = _lastByKey[key];
    if (last != null && now.difference(last) < repeatCooldown) return;
    if (_speaking != _Utterance.count && _tooSoon(now)) return;
    if (_speaking == _Utterance.count) {
      _ignoreDoneUntil = now.add(const Duration(milliseconds: 400));
      unawaited(_engine.stop().catchError((Object _) {}));
    }
    _say(_Utterance.correction, key, text, now);
  }

  /// The correction identified by [key] is no longer active.
  void resolved(String key) {
    if (_speaking == _Utterance.correction && _speakingKey == key) {
      _silence();
    }
  }

  /// Announces a rep count when nothing more important is being said.
  void count(int value) {
    if (!_canSpeak) return;
    final now = _now();
    _expireStale(now);
    if (_speaking != null) return;
    final lastCorrection = _lastByKey.values.fold<DateTime?>(
      null,
      (a, b) => a == null || b.isAfter(a) ? b : a,
    );
    if (lastCorrection != null &&
        now.difference(lastCorrection) < const Duration(seconds: 2)) {
      return;
    }
    _say(_Utterance.count, null, '$value', now);
  }

  /// Stops any speech immediately.
  void stop() => _silence();

  Future<void> dispose() async {
    _suspended = true;
    _silence();
  }

  bool _tooSoon(DateTime now) =>
      _lastSpokeAt != null && now.difference(_lastSpokeAt!) < minGap;

  void _say(_Utterance kind, String? key, String text, DateTime now) {
    _speaking = kind;
    _speakingKey = key;
    _lastSpokeAt = now;
    if (key != null) _lastByKey[key] = now;
    unawaited(
      _engine.speak(text).catchError((Object _) {
        _handleDone();
      }),
    );
  }

  void _silence() {
    if (_speaking == null) return;
    _speaking = null;
    _speakingKey = null;
    unawaited(_engine.stop().catchError((Object _) {}));
  }

  void _handleDone() {
    final ignoreUntil = _ignoreDoneUntil;
    if (ignoreUntil != null && _now().isBefore(ignoreUntil)) return;
    _speaking = null;
    _speakingKey = null;
  }
}
