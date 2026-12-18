import 'package:flutter/services.dart';

/// The words shown on the system's ringing screen.
class AlarmTexts {
  const AlarmTexts({
    required this.title,
    required this.stop,
    required this.awake,
  });

  final String title;
  final String stop;

  /// The button that stops this alarm and cancels the ones still to come.
  final String awake;
}

/// The system refused to hold that many alarms.
class AlarmLimitException implements Exception {}

/// Sets real alarms on the device.
abstract class AlarmScheduler {
  /// Asks the user, the first time. True when alarms are allowed.
  Future<bool> requestPermission();

  /// Replaces every alarm of this app with one per time in [times].
  Future<void> schedule(List<DateTime> times, AlarmTexts texts);

  Future<void> cancelAll();

  /// How many alarms of this app the system still holds.
  Future<int> pendingCount();

  /// True while one of this app's alarms is sounding.
  Future<bool> isRinging();

  Future<void> openSettings();
}

/// iOS: AlarmKit, through the channel in ios/Runner/AppDelegate.swift.
class AlarmKitScheduler implements AlarmScheduler {
  static const _channel = MethodChannel('nimbo/alarms');

  Future<bool>? _asking;

  /// The system refuses a second request while the first is still open, so
  /// callers that ask at the same time share one answer.
  @override
  Future<bool> requestPermission() {
    return _asking ??= _channel
        .invokeMethod<bool>('requestPermission')
        .then((allowed) => allowed ?? false)
        .whenComplete(() => _asking = null);
  }

  @override
  Future<void> schedule(List<DateTime> times, AlarmTexts texts) async {
    try {
      await _channel.invokeMethod<void>('schedule', {
        'times': [for (final time in times) time.millisecondsSinceEpoch],
        'title': texts.title,
        'stop': texts.stop,
        'awake': texts.awake,
      });
    } on PlatformException catch (error) {
      if (error.code == 'limit') throw AlarmLimitException();
      rethrow;
    }
  }

  @override
  Future<void> cancelAll() => _channel.invokeMethod<void>('cancelAll');

  @override
  Future<int> pendingCount() async =>
      await _channel.invokeMethod<int>('pendingCount') ?? 0;

  @override
  Future<bool> isRinging() async =>
      await _channel.invokeMethod<bool>('isRinging') ?? false;

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');
}
