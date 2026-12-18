import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The hidden way into the debug screen: [taps] quick taps on [child]. The
/// last two taps before it opens click softly, so the tester can feel the
/// count. Not announced to screen readers.
class SecretTap extends StatefulWidget {
  const SecretTap({super.key, required this.onUnlock, required this.child});

  final VoidCallback onUnlock;
  final Widget child;

  static const taps = 5;

  /// Longer than this between two taps starts the count again.
  static const between = Duration(milliseconds: 700);

  @override
  State<SecretTap> createState() => _SecretTapState();
}

class _SecretTapState extends State<SecretTap> {
  int _count = 0;
  Timer? _forget;

  void _tap() {
    _forget?.cancel();
    _count++;
    if (_count >= SecretTap.taps) {
      _count = 0;
      HapticFeedback.heavyImpact();
      widget.onUnlock();
      return;
    }
    if (_count >= SecretTap.taps - 2) HapticFeedback.selectionClick();
    _forget = Timer(SecretTap.between, () => _count = 0);
  }

  @override
  void dispose() {
    _forget?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _tap,
      child: widget.child,
    );
  }
}
