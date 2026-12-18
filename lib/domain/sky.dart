import 'dart:math' as math;

/// How the sky looks at one moment.
class SkyLook {
  const SkyLook({required this.night, this.glow = 0, this.dusk = false});

  static const day = SkyLook(night: 0);
  static const fullNight = SkyLook(night: 1);

  /// From 0 (full day) to 1 (full night).
  final double night;

  /// The warm light of a sunrise or a sunset: 0 away from them, 1 at their
  /// middle.
  final double glow;

  /// Whether [glow] is a sunset's (true) or a sunrise's.
  final bool dusk;

  /// Whether the sky is dark enough for the app to dress for the night.
  bool get dark => night >= darkFrom;

  /// How much night makes the sky dark.
  static const darkFrom = 0.3;

  static SkyLook lerp(SkyLook a, SkyLook b, double t) => SkyLook(
    night: a.night + (b.night - a.night) * t,
    glow: a.glow + (b.glow - a.glow) * t,
    // Only one of the two glows at a time: its color stays while it fades.
    dusk: a.glow * (1 - t) >= b.glow * t ? a.dusk : b.dusk,
  );

  @override
  bool operator ==(Object other) =>
      other is SkyLook &&
      other.night == night &&
      other.glow == glow &&
      other.dusk == dusk;

  @override
  int get hashCode => Object.hash(night, glow, dusk);

  @override
  String toString() => 'SkyLook(night: $night, glow: $glow, dusk: $dusk)';
}

/// When the sun rises and sets, in minutes after midnight. The same every
/// day: the app doesn't know where it is.
const sunriseStart = 6 * 60 + 30;
const sunriseEnd = 8 * 60;
const sunsetStart = 19 * 60;
const sunsetEnd = 20 * 60 + 30;

/// The sky at [time]: night, a sunrise that slowly turns into day, day, and
/// a sunset that slowly turns into night.
SkyLook skyAt(DateTime time) {
  final minutes = time.hour * 60 + time.minute + time.second / 60;
  if (minutes < sunriseStart || minutes >= sunsetEnd) return SkyLook.fullNight;
  if (minutes < sunriseEnd) {
    final t = (minutes - sunriseStart) / (sunriseEnd - sunriseStart);
    return SkyLook(night: 1 - _ease(t), glow: math.sin(math.pi * t));
  }
  if (minutes < sunsetStart) return SkyLook.day;
  final t = (minutes - sunsetStart) / (sunsetEnd - sunsetStart);
  return SkyLook(night: _ease(t), glow: math.sin(math.pi * t), dusk: true);
}

double _ease(double t) => t * t * (3 - 2 * t);
