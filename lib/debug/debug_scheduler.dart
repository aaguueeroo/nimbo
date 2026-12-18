import 'package:flutter/foundation.dart';

import '../platform/alarm_scheduler.dart';

/// One call the app made to the system, for the debug screen's log.
class DebugCall {
  const DebugCall(this.time, this.text);

  final DateTime time;
  final String text;
}

/// Stands between the app and the system's alarms, so the debug screen can
/// put the app in states that are hard to reach for real: no permission, a
/// failure, a slow system, an alarm ringing. What it isn't told to fake goes
/// to the real scheduler.
class DebugScheduler extends ChangeNotifier implements AlarmScheduler {
  DebugScheduler(this._real, {this._clock = DateTime.now});

  final AlarmScheduler _real;
  final DateTime Function() _clock;

  /// How long a fake alarm "rings" after its time.
  static const fakeRing = Duration(seconds: 30);

  bool _fakeAlarms = false;
  bool? _permission;
  bool _failSchedule = false;
  bool _ringing = false;
  Duration _delay = Duration.zero;
  List<DateTime> _fakeTimes = [];

  /// The last calls, oldest first.
  final List<DebugCall> calls = [];

  /// Keeps the alarms in memory instead of setting them on the device. Each
  /// one "rings" for [fakeRing] after its time, and nothing sounds.
  bool get fakeAlarms => _fakeAlarms;
  set fakeAlarms(bool value) {
    _fakeAlarms = value;
    _fakeTimes = [];
    notifyListeners();
  }

  /// Null asks the system; true or false answers for it.
  bool? get permission => _permission;
  set permission(bool? value) {
    _permission = value;
    notifyListeners();
  }

  /// Every attempt to set the alarms fails.
  bool get failSchedule => _failSchedule;
  set failSchedule(bool value) {
    _failSchedule = value;
    notifyListeners();
  }

  /// Says an alarm is ringing, whatever the system says.
  bool get ringing => _ringing;
  set ringing(bool value) {
    _ringing = value;
    notifyListeners();
  }

  /// How long the system takes to answer a permission request or to set
  /// the alarms: long enough to see the app wait.
  Duration get delay => _delay;
  set delay(Duration value) {
    _delay = value;
    notifyListeners();
  }

  @override
  Future<bool> requestPermission() => _logged('requestPermission', () async {
    await _wait();
    return _permission ?? await _real.requestPermission();
  });

  @override
  Future<void> schedule(List<DateTime> times, AlarmTexts texts) =>
      _logged('schedule(${times.length})', () async {
        await _wait();
        if (_failSchedule) throw StateError('failing on purpose');
        if (_fakeAlarms) {
          _fakeTimes = [...times];
        } else {
          await _real.schedule(times, texts);
        }
      });

  @override
  Future<void> cancelAll() => _logged('cancelAll', () async {
    if (_fakeAlarms) {
      _fakeTimes = [];
    } else {
      await _real.cancelAll();
    }
  });

  @override
  Future<int> pendingCount() async {
    if (!_fakeAlarms) return _real.pendingCount();
    final now = _clock();
    return _fakeTimes.where((time) => time.isAfter(now)).length;
  }

  @override
  Future<bool> isRinging() async {
    if (_ringing) return true;
    if (!_fakeAlarms) return _real.isRinging();
    final now = _clock();
    return _fakeTimes.any(
      (time) => !now.isBefore(time) && now.isBefore(time.add(fakeRing)),
    );
  }

  @override
  Future<void> openSettings() =>
      _logged('openSettings', () => _real.openSettings());

  Future<void> _wait() async {
    if (_delay > Duration.zero) await Future<void>.delayed(_delay);
  }

  Future<T> _logged<T>(String name, Future<T> Function() call) async {
    try {
      final result = await call();
      _log('$name → ${result ?? 'ok'}');
      return result;
    } on Object catch (error) {
      _log('$name → $error');
      rethrow;
    }
  }

  void _log(String text) {
    calls.add(DebugCall(_clock(), text));
    if (calls.length > 40) calls.removeAt(0);
    notifyListeners();
  }
}
