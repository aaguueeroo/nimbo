import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../domain/alarm_plan.dart';
import '../platform/alarm_scheduler.dart';
import '../sky_controller.dart';
import '../ui/theme.dart';
import 'debug_scheduler.dart';

/// Whether the app is built with the debug tools: always in debug builds,
/// and in profile builds made with `--dart-define=NIMBO_DEBUG_TOOLS=true`,
/// where animations run as smoothly as in the store app. Never in a release
/// build: this is a constant, so the compiler leaves every piece of the
/// tools out of it.
const bool debugToolsEnabled =
    kDebugMode || (kProfileMode && bool.fromEnvironment('NIMBO_DEBUG_TOOLS'));

/// What the debug screen changes, kept for as long as the app runs.
class DebugTools {
  final looks = DebugLooks();

  /// Set by [wrapScheduler].
  DebugScheduler? scheduler;

  /// The plan from before the first preset, to go back to.
  AlarmPlan? planBeforePresets;

  /// Puts the system's alarms in the debug screen's hands.
  AlarmScheduler wrapScheduler(AlarmScheduler real) =>
      scheduler = DebugScheduler(real);
}

/// Times of day whose sky is worth a look, in minutes after midnight.
const skyPresets = <(int, String)>[
  (2 * 60, 'Night'),
  (7 * 60 + 15, 'Sunrise'),
  (13 * 60, 'Day'),
  (19 * 60 + 45, 'Sunset'),
];

/// The time of day the sky shows in place of the clock's, or null.
int? debugSkyMinutes(SkyController sky) {
  final time = sky.debugTime;
  return time == null ? null : time.hour * 60 + time.minute;
}

void setDebugSky(SkyController sky, int? minutes) {
  sky.debugTime = minutes == null ? null : DateTime(2000, 1, 1, 0, minutes);
}

/// How the app looks and moves, as changed on the debug screen. Null means
/// "as the system says".
class DebugLooks extends ChangeNotifier {
  double? _textScale;
  Locale? _locale;
  bool? _use24HourClock;
  bool? _reduceMotion;
  bool _layoutBounds = false;
  bool _repaints = false;
  bool _performance = false;
  bool _semantics = false;

  /// What the system asked for, under the changes: the debug screen itself
  /// keeps the system's text size, to stay usable at any size picked.
  MediaQueryData? systemMedia;

  double? get textScale => _textScale;
  set textScale(double? value) => _change(() => _textScale = value);

  Locale? get locale => _locale;
  set locale(Locale? value) => _change(() => _locale = value);

  bool? get use24HourClock => _use24HourClock;
  set use24HourClock(bool? value) => _change(() => _use24HourClock = value);

  bool? get reduceMotion => _reduceMotion;
  set reduceMotion(bool? value) => _change(() => _reduceMotion = value);

  /// How many times slower every animation runs: Flutter's and the
  /// mascot's, which runs on a Flutter ticker too.
  double get slowMotion => timeDilation;
  set slowMotion(double value) => _change(() => timeDilation = value);

  /// Outlines every box. Debug builds only.
  bool get layoutBounds => _layoutBounds;
  set layoutBounds(bool value) => _change(() {
    _layoutBounds = debugPaintSizeEnabled = value;
    _repaintEverything();
  });

  /// Paints each repaint in a new color. Debug builds only.
  bool get repaints => _repaints;
  set repaints(bool value) => _change(() {
    _repaints = debugRepaintRainbowEnabled = value;
    _repaintEverything();
  });

  bool get performance => _performance;
  set performance(bool value) => _change(() => _performance = value);

  /// Shows what a screen reader reads, in place of the app.
  bool get semantics => _semantics;
  set semantics(bool value) => _change(() => _semantics = value);

  /// The changes in force, in a few words each.
  List<String> get notes => [
    if (slowMotion != 1) 'Slow ×${_number(slowMotion)}',
    if (_textScale case final scale?) 'Text ×${_number(scale)}',
    if (_locale case final locale?) locale.languageCode.toUpperCase(),
    if (_use24HourClock case final use24?) use24 ? '24 h' : '12 h',
    if (_reduceMotion case final reduce?) reduce ? 'Less motion' : 'Motion',
  ];

  void reset() => _change(() {
    _textScale = null;
    _locale = null;
    _use24HourClock = null;
    _reduceMotion = null;
    timeDilation = 1;
    _performance = false;
    _semantics = false;
    if (_layoutBounds || _repaints) {
      _layoutBounds = debugPaintSizeEnabled = false;
      _repaints = debugRepaintRainbowEnabled = false;
      _repaintEverything();
    }
  });

  /// For MaterialApp.builder: puts the changes over the whole app, and a
  /// badge on top while any is in force, so nobody forgets them.
  Widget wrap(BuildContext context, Widget? child) {
    final media = MediaQuery.of(context);
    systemMedia = media;
    final notes = this.notes;
    return MediaQuery(
      data: media.copyWith(
        textScaler: switch (_textScale) {
          null => media.textScaler,
          final scale => TextScaler.linear(scale),
        },
        alwaysUse24HourFormat: _use24HourClock ?? media.alwaysUse24HourFormat,
        disableAnimations: _reduceMotion ?? media.disableAnimations,
      ),
      child: Stack(
        children: [
          ?child,
          if (notes.isNotEmpty)
            Positioned(
              top: media.padding.top + 2,
              left: 0,
              right: 0,
              child: IgnorePointer(child: Center(child: _Badge(notes))),
            ),
        ],
      ),
    );
  }

  void _change(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// The paint flags only show on what paints again.
  static void _repaintEverything() {
    void visit(RenderObject object) {
      object.markNeedsPaint();
      object.visitChildren(visit);
    }

    for (final view in RendererBinding.instance.renderViews) {
      visit(view);
    }
  }
}

String _number(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

class _Badge extends StatelessWidget {
  const _Badge(this.notes);

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Material(
        color: Sky.ink.withValues(alpha: 0.82),
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Text(
            'DEBUG · ${notes.join(' · ')}',
            style: nunito(11, 800, Colors.white),
          ),
        ),
      ),
    );
  }
}
