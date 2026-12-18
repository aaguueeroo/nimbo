import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../domain/mascot_mood.dart';
import '../theme.dart';
import 'mascot.dart';

/// The mascot as the home screen shows it: the button that sets the alarms
/// and turns them off, with its caption under it. Big and alone at rest, or
/// small in the strip on top as the details scroll in.
///
/// The debug screen's mascot lab draws it with this too, so what it shows
/// is what the home screen shows.
class MascotButton extends StatefulWidget {
  const MascotButton({
    super.key,
    required this.controller,
    required this.width,
    required this.heroHeight,
    required this.stripHeight,
    required this.shrink,
    required this.dark,
    required this.label,
    required this.toggled,
    required this.on,
    required this.ringing,
    required this.onTap,
    this.mood = MascotMood.calm,
  });

  final MascotController controller;

  /// The room the mascot has alone, and the height of the strip it shrinks
  /// into.
  final double width;
  final double heroHeight;
  final double stripHeight;

  /// From 0 (alone on the screen) to 1 (the strip on top).
  final double shrink;

  /// From 0 (a light sky) to 1 (a dark one).
  final double dark;

  /// What a tap does, shown under the mascot and read by screen readers.
  final String label;

  /// Whether the alarms are set, for screen readers.
  final bool toggled;
  final bool on;
  final bool ringing;
  final MascotMood mood;
  final VoidCallback onTap;

  @override
  State<MascotButton> createState() => _MascotButtonState();
}

class _MascotButtonState extends State<MascotButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    // The drawing has air around it: let that part spill out of the box.
    final big = math.min(widget.width * 0.96, widget.heroHeight * 0.9);
    final square = lerpDouble(big, widget.stripHeight * 1.34, widget.shrink)!;
    final caption = (1 - widget.shrink * 3).clamp(0.0, 1.0);
    return Center(
      child: SizedBox(
        width: square * 0.8,
        child: Semantics(
          button: true,
          toggled: widget.toggled,
          label: label,
          excludeSemantics: true,
          onTap: widget.onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: OverflowBox(
                      minWidth: square,
                      maxWidth: square,
                      minHeight: square,
                      maxHeight: square,
                      child: Transform.translate(
                        offset: Offset(0, -square * (0.11 + 0.05 * caption)),
                        child: AnimatedScale(
                          scale: _pressed ? 0.94 : 1,
                          duration: const Duration(milliseconds: 110),
                          curve: Curves.easeOut,
                          child: Mascot(
                            controller: widget.controller,
                            on: widget.on,
                            ringing: widget.ringing,
                            mood: widget.mood,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (caption > 0)
                  Positioned(
                    bottom: 6,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: caption,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            label,
                            key: ValueKey(label),
                            style: nunito(
                              17,
                              800,
                              Sky.onSky(widget.dark).withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
