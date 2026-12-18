import 'package:flutter/material.dart';

import '../domain/sky.dart';

/// The colors of the app. The sky follows the time of day.
abstract final class Sky {
  static const ink = Color(0xFF2F3A6B);
  static const inkSoft = Color(0xFF7C86B2);
  static const periwinkle = Color(0xFF6F8CFF);
  static const periwinkleDeep = Color(0xFF5870F0);
  static const mist = Color(0xFFEFF3FF);
  static const peach = Color(0xFFFFE2CC);
  static const peachInk = Color(0xFFB5622B);
  static const sun = Color(0xFFFFD98A);

  static const _dayTop = Color(0xFF8FC2FF);
  static const _dayMiddle = Color(0xFFC6DDFF);
  static const _dayBottom = Color(0xFFFFE6D6);
  static const _nightTop = Color(0xFF1B2150);
  static const _nightMiddle = Color(0xFF3A3F86);
  static const _nightBottom = Color(0xFF7B6FB8);

  static const _dawnTop = Color(0xFF7F8FD6);
  static const _dawnMiddle = Color(0xFFF4B6C2);
  static const _dawnBottom = Color(0xFFFFD9A8);
  static const _duskTop = Color(0xFF5A569E);
  static const _duskMiddle = Color(0xFFE88A8A);
  static const _duskBottom = Color(0xFFFFB36B);

  /// The background gradient, from the top down. A sunrise or a sunset
  /// glows from the horizon up, so the bottom takes most of its color.
  static List<Color> gradient(SkyLook look) {
    final night = look.night;
    final glow = look.glow;
    final dusk = look.dusk;
    return [
      Color.lerp(
        Color.lerp(_dayTop, _nightTop, night),
        dusk ? _duskTop : _dawnTop,
        glow * 0.7,
      )!,
      Color.lerp(
        Color.lerp(_dayMiddle, _nightMiddle, night),
        dusk ? _duskMiddle : _dawnMiddle,
        glow * 0.85,
      )!,
      Color.lerp(
        Color.lerp(_dayBottom, _nightBottom, night),
        dusk ? _duskBottom : _dawnBottom,
        glow,
      )!,
    ];
  }

  /// Text set straight on the sky.
  /// [dark] runs from 0 (a light sky) to 1 (a dark one).
  static Color onSky(double dark) => Color.lerp(ink, Colors.white, dark)!;
}

/// Nunito, the app's round typeface, at [weight] (400 to 900).
TextStyle nunito(double size, int weight, Color color, {double? height}) {
  return TextStyle(
    fontFamily: 'Nunito',
    fontSize: size,
    fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
    fontVariations: [FontVariation('wght', weight.toDouble())],
    color: color,
    height: height,
    letterSpacing: 0,
  );
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Sky.periwinkle,
      primary: Sky.periwinkle,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}
