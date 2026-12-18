import 'package:flutter/material.dart';

import '../theme.dart';

/// An alarm clock, or two: one in front and the edge of another behind it,
/// the way a "people" icon shows a second person.
class AlarmClockIcon extends StatelessWidget {
  const AlarmClockIcon({
    super.key,
    required this.color,
    this.two = false,
    this.size = 26,
  });

  final Color color;
  final bool two;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(two ? size * 1.3 : size, size),
      painter: _ClockPainter(color: color, two: two),
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter({required this.color, required this.two});

  final Color color;
  final bool two;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24-unit-high grid.
    final u = size.height / 24;
    if (!two) {
      _clock(canvas, Offset(12 * u, 13.2 * u), u, hands: true);
      return;
    }
    final front = Offset(19.6 * u, 13.8 * u);
    canvas.saveLayer(Offset.zero & size, Paint());
    _clock(canvas, Offset(10 * u, 12.2 * u), u * 0.86, hands: false);
    // A gap around the front clock, so the two read as separate.
    final clear = Paint()..blendMode = BlendMode.clear;
    canvas.drawCircle(front, 10.4 * u, clear);
    _bells(canvas, front, u, clear..strokeWidth = 6.6 * u);
    canvas.restore();
    _clock(canvas, front, u, hands: true);
  }

  void _bells(Canvas canvas, Offset c, double u, Paint paint) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        c + Offset(side * 7.9 * u, -7.2 * u),
        c + Offset(side * 5.0 * u, -9.7 * u),
        paint,
      );
    }
  }

  void _clock(Canvas canvas, Offset c, double u, {required bool hands}) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2 * u;
    canvas.drawCircle(c, 7.4 * u, stroke);
    _bells(
      canvas,
      c,
      u,
      Paint()
        ..color = color
        ..strokeWidth = 2.6 * u,
    );
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        c + Offset(side * 5.0 * u, 6.6 * u),
        c + Offset(side * 6.2 * u, 8.2 * u),
        stroke,
      );
    }
    if (hands) {
      canvas.drawLine(c, c + Offset(0, -3.8 * u), stroke);
      canvas.drawLine(c, c + Offset(2.7 * u, 1.6 * u), stroke);
    }
  }

  @override
  bool shouldRepaint(_ClockPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.two != two;
}

/// The two tabs: one alarm, or several. [position] runs from 0 (one) to 1
/// (several) and may sit in between while the user slides.
class ModeTabs extends StatelessWidget {
  const ModeTabs({
    super.key,
    required this.position,
    required this.singleLabel,
    required this.multipleLabel,
    required this.onSelected,
    required this.ink,
    required this.inkSoft,
  });

  final double position;
  final String singleLabel;
  final String multipleLabel;

  /// Called with true for the one-alarm tab.
  final ValueChanged<bool> onSelected;
  final Color ink;
  final Color inkSoft;

  @override
  Widget build(BuildContext context) {
    Widget tab({required bool single}) {
      final selected = single ? 1 - position : position;
      final color = Color.lerp(inkSoft, ink, selected)!;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected > 0.5,
          label: single ? singleLabel : multipleLabel,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelected(single),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlarmClockIcon(two: !single, color: color, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      single ? singleLabel : multipleLabel,
                      style: nunito(15, 800, color),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Stack(
        children: [
          Align(
            alignment: Alignment(position * 2 - 1, 0),
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(21),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5870F0).withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(children: [tab(single: true), tab(single: false)]),
        ],
      ),
    );
  }
}
