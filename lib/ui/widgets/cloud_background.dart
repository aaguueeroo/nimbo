import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/sky.dart';
import '../theme.dart';

/// The sky behind everything: a gradient, a sun or a moon, and clouds that
/// drift slowly.
class CloudBackground extends StatefulWidget {
  const CloudBackground({super.key, required this.look});

  final SkyLook look;

  @override
  State<CloudBackground> createState() => _CloudBackgroundState();
}

class _CloudBackgroundState extends State<CloudBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 240),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No drifting for people who asked the system for less motion.
    if (MediaQuery.disableAnimationsOf(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: Sky.gradient(widget.look),
            stops: const [0, 0.5, 1],
          ),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _SkyPainter(drift: _drift, look: widget.look),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

/// Where the middle of the sun and the moon is, from the top right corner.
const double sunFromRight = 64;
const double sunFromTop = 110;

class _Cloud {
  const _Cloud(this.y, this.width, this.laps, this.phase, this.opacity);

  /// Vertical position, as a fraction of the height.
  final double y;
  final double width;

  /// Whole crossings per loop of the animation, so the loop has no jump.
  final int laps;
  final double phase;
  final double opacity;
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.drift, required this.look})
    : super(repaint: drift);

  final Animation<double> drift;
  final SkyLook look;

  double get night => look.night;

  /// Stars wait for the glow of the sun to go.
  double get starlight => night * (1 - look.glow);

  static const _clouds = [
    _Cloud(0.05, 210, 1, 0.62, 0.55),
    _Cloud(0.17, 130, 2, 0.10, 0.75),
    _Cloud(0.36, 260, 1, 0.20, 0.35),
    _Cloud(0.55, 150, 3, 0.78, 0.45),
    _Cloud(0.72, 230, 2, 0.45, 0.40),
    _Cloud(0.88, 180, 1, 0.92, 0.55),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _paintSunAndMoon(canvas, size);
    if (starlight > 0) _paintStars(canvas, size);

    // Clouds catch the warm light of a sunrise or a sunset.
    final color = Color.lerp(
      Color.lerp(Colors.white, const Color(0xFFB9C0F2), night),
      look.dusk ? const Color(0xFFFFC9B0) : const Color(0xFFFFE3DA),
      look.glow * 0.7,
    )!;
    for (final cloud in _clouds) {
      final travel = size.width + cloud.width;
      final x =
          ((cloud.phase + drift.value * cloud.laps) % 1) * travel - cloud.width;
      final opacity = cloud.opacity * (1 - 0.55 * night);
      canvas.drawPath(
        cloudPath(Offset(x, size.height * cloud.y), cloud.width),
        Paint()..color = color.withValues(alpha: opacity),
      );
    }
  }

  /// The sun and the moon turn around a point off the right edge, level
  /// with their place in the sky: the sun goes down and out of sight in the
  /// first half of the way to the night, and the moon comes up the same way
  /// in the second half. Nothing fades: they only move.
  void _paintSunAndMoon(Canvas canvas, Size size) {
    const radius = 140.0;
    // Far enough around for the sun's halo to be off the screen too.
    const away = 100 * math.pi / 180;
    final pivot = Offset(size.width - sunFromRight + radius, sunFromTop);
    const place = Offset(-radius, 0);

    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    if (night < 0.5) {
      canvas.rotate(-away * night / 0.5);
      // A low sun is more orange.
      final halo = Color.lerp(Sky.sun, const Color(0xFFFFA95E), look.glow)!;
      final disc = Color.lerp(
        const Color(0xFFFFE9B0),
        const Color(0xFFFFC27A),
        look.glow,
      )!;
      canvas.drawCircle(
        place,
        90,
        Paint()
          ..shader = RadialGradient(
            colors: [halo.withValues(alpha: 0.75), halo.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: place, radius: 90)),
      );
      canvas.drawCircle(place, 34, Paint()..color = disc);
    } else {
      canvas.rotate(-away * (1 - night) / 0.5);
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: place, radius: 30)),
        Path()..addOval(
          Rect.fromCircle(center: place + const Offset(14, -10), radius: 27),
        ),
      );
      canvas.drawPath(moon, Paint()..color = const Color(0xFFFFF3CF));
    }
    canvas.restore();
  }

  void _paintStars(Canvas canvas, Size size) {
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 46; i++) {
      final position = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height * 0.75,
      );
      paint.color = Colors.white.withValues(
        alpha: starlight * (0.35 + random.nextDouble() * 0.55),
      );
      canvas.drawCircle(position, 0.8 + random.nextDouble() * 1.3, paint);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) => oldDelegate.look != look;
}

/// A puffy cloud, [width] wide, with its top-left corner at [origin].
Path cloudPath(Offset origin, double width) {
  final s = width / 160;
  Offset at(double x, double y) => origin + Offset(x * s, y * s);
  return Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(at(4, 46), at(156, 92)),
        Radius.circular(23 * s),
      ),
    )
    ..addOval(Rect.fromCircle(center: at(50, 46), radius: 28 * s))
    ..addOval(Rect.fromCircle(center: at(92, 36), radius: 36 * s))
    ..addOval(Rect.fromCircle(center: at(126, 54), radius: 24 * s));
}
