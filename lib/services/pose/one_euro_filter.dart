import 'dart:math' as math;

/// One Euro filter (Casiez et al., CHI 2012): smooths jitter at low speed
/// while staying responsive during fast movement. Used on joint angles so
/// the rep phase does not flicker around a threshold.
class OneEuroFilter {
  OneEuroFilter({this.minCutoff = 1.2, this.beta = 0.02, this.dCutoff = 1.0});

  /// Cutoff frequency (Hz) at rest; lower = smoother.
  final double minCutoff;

  /// Speed coefficient; higher = less lag while moving.
  final double beta;

  /// Cutoff for the derivative estimate.
  final double dCutoff;

  double? _x;
  double _dx = 0;
  int? _tMs;

  static double _alpha(double cutoff, double dt) {
    final tau = 1 / (2 * math.pi * cutoff);
    return 1 / (1 + tau / dt);
  }

  double filter(double value, int timestampMs) {
    final prevX = _x;
    final prevT = _tMs;
    if (prevX == null || prevT == null || timestampMs <= prevT) {
      _x = value;
      _tMs = timestampMs;
      return value;
    }
    final dt = (timestampMs - prevT) / 1000;
    final dx = (value - prevX) / dt;
    _dx = _dx + _alpha(dCutoff, dt) * (dx - _dx);
    final cutoff = minCutoff + beta * _dx.abs();
    final x = prevX + _alpha(cutoff, dt) * (value - prevX);
    _x = x;
    _tMs = timestampMs;
    return x;
  }

  void reset() {
    _x = null;
    _dx = 0;
    _tMs = null;
  }
}
