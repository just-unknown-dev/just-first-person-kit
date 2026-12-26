import 'dart:math' as math;

/// Steps of a damped spring worked out exactly, not summed up: they come
/// to the same at any frame rate, and a slow frame cannot make a stiff
/// spring swing further instead of settling.
abstract final class Spring {
  /// Where a value at [at] moving at [speed] is [dt] seconds on, and how
  /// fast it then moves, pulled to [to] by [stiffness] and slowed by
  /// [damping] (too little to stop it swinging: under 2√stiffness).
  static (double at, double speed) step(
    double at,
    double speed,
    double dt, {
    required double stiffness,
    required double damping,
    double to = 0,
  }) {
    final a = damping / 2;
    assert(stiffness > a * a, 'a spring that does not swing');
    final w = math.sqrt(stiffness - a * a);
    final off = at - to;
    final fade = math.exp(-a * dt), c = math.cos(w * dt), s = math.sin(w * dt);
    return (
      to + fade * (off * c + (speed + a * off) / w * s),
      fade * (speed * c - (a * speed + stiffness * off) / w * s),
    );
  }
}
