import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'domain/sky.dart';

/// The sky of the app: it follows the clock, unless the user asked for day
/// or night by hand.
class SkyController extends ChangeNotifier {
  SkyController({this._clock = DateTime.now}) {
    _natural = skyAt(_clock());
  }

  static const _key = 'sky_dark';

  final DateTime Function() _clock;
  late SkyLook _natural;

  /// The user's choice, kept until the clock agrees with it.
  bool? _chosenDark;

  DateTime? _debugTime;

  SkyLook get look => switch ((_debugTime, _chosenDark)) {
    (final time?, _) => skyAt(time),
    (null, null) => _natural,
    (null, true) => SkyLook.fullNight,
    (null, false) => SkyLook.day,
  };

  /// For the debug tools: the sky shows this time of day instead of the
  /// clock's, until set back to null or the user taps the sun or the moon.
  /// Not saved.
  DateTime? get debugTime => _debugTime;
  set debugTime(DateTime? time) {
    _debugTime = time;
    notifyListeners();
  }

  bool get dark => look.dark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _chosenDark = prefs.getBool(_key);
    } on Object {
      // Nothing saved that can be read: follow the clock.
    }
    _natural = skyAt(_clock());
    _dropChoiceIfCaughtUp();
    notifyListeners();
  }

  /// Catches up with the clock.
  void refresh() {
    final before = look;
    _natural = skyAt(_clock());
    _dropChoiceIfCaughtUp();
    if (look != before) notifyListeners();
  }

  /// Switches between day and night by hand.
  void toggle() {
    final wanted = !dark;
    _debugTime = null;
    _natural = skyAt(_clock());
    // Asking for what the clock already shows goes back to the clock.
    _chosenDark = wanted == _natural.dark ? null : wanted;
    _save();
    notifyListeners();
  }

  void _dropChoiceIfCaughtUp() {
    if (_chosenDark != null && _chosenDark == _natural.dark) {
      _chosenDark = null;
      _save();
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chosen = _chosenDark;
      if (chosen == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setBool(_key, chosen);
      }
    } on Object {
      // Not saved: the choice lasts until the app closes.
    }
  }
}
