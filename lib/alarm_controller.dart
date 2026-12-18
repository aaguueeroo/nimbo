import 'package:flutter/foundation.dart';

import 'data/alarm_store.dart';
import 'domain/alarm_plan.dart';
import 'domain/mascot_mood.dart';
import 'platform/alarm_scheduler.dart';

enum AlarmIssue { permissionDenied, failed }

/// The state of the one screen: the plan, and whether its alarms are set.
class AlarmController extends ChangeNotifier {
  AlarmController({
    required this._scheduler,
    required this._store,
    this._clock = DateTime.now,
  });

  /// More than this is a mistake, not a wake-up plan.
  static const int maxAlarms = 60;

  final AlarmScheduler _scheduler;
  final AlarmStore _store;
  final DateTime Function() _clock;

  AlarmPlan _plan = AlarmPlan.initial;
  List<PlannedAlarm> _scheduled = const [];
  bool _loaded = false;
  bool _busy = false;
  bool _applying = false;
  bool _applyAgain = false;

  /// What the user asked for; [active] is what the system holds.
  bool _wanted = false;
  AlarmIssue? _issue;
  bool _permissionDenied = false;
  bool _ringing = false;

  /// Set by the screen, in the user's language.
  AlarmTexts texts = const AlarmTexts(
    title: 'Time to wake up',
    stop: 'Stop',
    awake: "I'm awake",
  );

  AlarmPlan get plan => _plan;
  bool get loaded => _loaded;
  bool get busy => _busy;
  AlarmIssue? get issue =>
      _permissionDenied ? AlarmIssue.permissionDenied : _issue;

  /// True while alarms are set and at least one is still to ring.
  bool get active => _scheduled.isNotEmpty;

  /// The alarms to show: the ones set, or the ones the plan would set.
  List<PlannedAlarm> get alarms {
    final now = _clock();
    if (active) {
      return _scheduled.where((alarm) => alarm.time.isAfter(now)).toList();
    }
    return upcomingAlarms(_plan, now);
  }

  /// True while one of the alarms is ringing on the device.
  bool get ringing => _ringing;

  /// How the mascot feels: it follows the clock through the wake-up window
  /// while the alarms are set, and is calm otherwise and while one rings.
  MascotMood get mood {
    if (!active || _ringing) return MascotMood.calm;
    return mascotMood(
      plan: _plan,
      deadline: _scheduled.last.time,
      now: _clock(),
    );
  }

  bool get tooMany => alarmSlots(_plan).length > maxAlarms;

  Future<void> load() async {
    final saved = await _store.load();
    _plan = saved.plan;
    _scheduled = saved.scheduled;
    _wanted = active;
    _loaded = true;
    await refresh();
    await checkPermission();
  }

  /// Asks for permission to set alarms: the system asks the user the first
  /// time, and afterwards answers by itself. Called when the app starts and
  /// each time it comes back to the front, so a change made in Settings shows.
  Future<void> checkPermission() async {
    try {
      _permissionDenied = !await _scheduler.requestPermission();
    } on Object {
      // Can't ask right now: setting the alarms will ask again.
    }
    notifyListeners();
  }

  /// Catches up with the clock and with alarms cancelled outside the app.
  Future<void> refresh() async {
    try {
      _ringing = await _scheduler.isRinging();
    } on Object {
      _ringing = false;
    }
    if (active && !_applying) {
      final now = _clock();
      var remaining = _scheduled.where((a) => a.time.isAfter(now)).toList();
      if (remaining.isNotEmpty) {
        try {
          if (await _scheduler.pendingCount() == 0) remaining = [];
        } on Object {
          // Can't ask the system right now: keep what we know.
        }
      }
      if (remaining.length != _scheduled.length && !_applying) {
        _scheduled = remaining;
        _wanted = active;
        await _store.saveScheduled(_scheduled);
      }
    }
    notifyListeners();
  }

  void updatePlan(AlarmPlan plan) {
    if (plan == _plan) return;
    _plan = plan;
    _issue = null;
    notifyListeners();
    _store.savePlan(plan);
    if (_wanted) {
      // Alarms that are on follow the plan as it changes.
      tooMany ? turnOff() : _apply();
    }
  }

  Future<void> turnOn() async {
    if (_busy || tooMany) return;
    _busy = true;
    _wanted = true;
    _issue = null;
    notifyListeners();
    try {
      _permissionDenied = !await _scheduler.requestPermission();
      if (_permissionDenied) {
        _wanted = false;
      } else {
        await _apply();
      }
    } on Object {
      _wanted = false;
      _issue = AlarmIssue.failed;
    }
    _busy = false;
    notifyListeners();
  }

  Future<void> turnOff() async {
    _wanted = false;
    _scheduled = const [];
    _issue = null;
    notifyListeners();
    await _store.saveScheduled(_scheduled);
    try {
      await _scheduler.cancelAll();
    } on Object {
      _issue = AlarmIssue.failed;
      notifyListeners();
    }
  }

  Future<void> openSettings() => _scheduler.openSettings();

  /// Hands the plan's alarms to the system. Calls made while one is running
  /// are folded into one more run with the latest plan.
  Future<void> _apply() async {
    if (_applying) {
      _applyAgain = true;
      return;
    }
    _applying = true;
    try {
      do {
        _applyAgain = false;
        final alarms = upcomingAlarms(_plan, _clock());
        try {
          await _scheduler.schedule([for (final a in alarms) a.time], texts);
          if (_wanted) {
            _scheduled = alarms;
            _issue = null;
          } else {
            // Turned off while the system was still setting them.
            _scheduled = const [];
            await _scheduler.cancelAll();
          }
        } on Object {
          // The system holds no alarms of ours after a failed schedule.
          _scheduled = const [];
          _wanted = false;
          _issue = AlarmIssue.failed;
        }
        await _store.saveScheduled(_scheduled);
        notifyListeners();
      } while (_applyAgain && _wanted);
    } finally {
      _applying = false;
    }
  }
}
