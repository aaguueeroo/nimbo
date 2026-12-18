/// The user's wake-up window: alarms from [startMinutes] to [endMinutes]
/// (minutes after midnight), one every [intervalMinutes].
class AlarmPlan {
  const AlarmPlan({
    required this.startMinutes,
    required this.endMinutes,
    required this.intervalMinutes,
    required this.extraAtEnd,
    this.single = false,
  });

  static const AlarmPlan initial = AlarmPlan(
    startMinutes: 9 * 60,
    endMinutes: 10 * 60 + 30,
    intervalMinutes: 15,
    extraAtEnd: false,
  );

  static const int minutesPerDay = 24 * 60;

  final int startMinutes;
  final int endMinutes;
  final int intervalMinutes;

  /// Adds one alarm halfway through the last gap.
  final bool extraAtEnd;

  /// One alarm only, at [startMinutes]. The rest of the plan is kept for
  /// when the user goes back to several alarms.
  final bool single;

  /// Length of the window. An end before the start means the next day.
  int get windowMinutes => (endMinutes - startMinutes) % minutesPerDay;

  AlarmPlan copyWith({
    int? startMinutes,
    int? endMinutes,
    int? intervalMinutes,
    bool? extraAtEnd,
    bool? single,
  }) {
    return AlarmPlan(
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      extraAtEnd: extraAtEnd ?? this.extraAtEnd,
      single: single ?? this.single,
    );
  }

  Map<String, Object> toJson() => {
    'start': startMinutes,
    'end': endMinutes,
    'interval': intervalMinutes,
    'extra': extraAtEnd,
    'single': single,
  };

  static AlarmPlan fromJson(Map<String, Object?> json) {
    int minutes(Object? value, int fallback) =>
        value is int && value >= 0 && value < minutesPerDay ? value : fallback;
    final interval = json['interval'];
    return AlarmPlan(
      startMinutes: minutes(json['start'], initial.startMinutes),
      endMinutes: minutes(json['end'], initial.endMinutes),
      intervalMinutes: interval is int && interval > 0
          ? interval
          : initial.intervalMinutes,
      extraAtEnd: json['extra'] == true,
      single: json['single'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AlarmPlan &&
      other.startMinutes == startMinutes &&
      other.endMinutes == endMinutes &&
      other.intervalMinutes == intervalMinutes &&
      other.extraAtEnd == extraAtEnd &&
      other.single == single;

  @override
  int get hashCode => Object.hash(
    startMinutes,
    endMinutes,
    intervalMinutes,
    extraAtEnd,
    single,
  );
}

/// One alarm of a plan, as minutes after the window's start.
class AlarmSlot {
  const AlarmSlot(this.offsetMinutes, {this.isExtra = false});

  final int offsetMinutes;

  /// True for the halfway alarm added by [AlarmPlan.extraAtEnd].
  final bool isExtra;
}

/// One alarm at a real date and time.
class PlannedAlarm {
  const PlannedAlarm(this.time, {this.isExtra = false});

  final DateTime time;
  final bool isExtra;
}

/// The alarms of [plan], in order.
///
/// A single plan has one, at the start. Otherwise: one at the start, one
/// every interval, and always one at the end of the
/// window, even when the interval does not divide it evenly.
List<AlarmSlot> alarmSlots(AlarmPlan plan) {
  if (plan.single) return const [AlarmSlot(0)];
  final window = plan.windowMinutes;
  final step = plan.intervalMinutes;
  final slots = <AlarmSlot>[
    for (var offset = 0; offset <= window; offset += step) AlarmSlot(offset),
  ];
  if (slots.last.offsetMinutes != window) slots.add(AlarmSlot(window));

  if (plan.extraAtEnd && slots.length >= 2) {
    final previous = slots[slots.length - 2].offsetMinutes;
    final gap = window - previous;
    if (gap >= 2) {
      slots.insert(
        slots.length - 1,
        AlarmSlot(previous + gap ~/ 2, isExtra: true),
      );
    }
  }
  return slots;
}

/// The alarms of [plan] that are still to ring after [now], for the nearest
/// window: the one under way if it has alarms left, otherwise the next one.
List<PlannedAlarm> upcomingAlarms(AlarmPlan plan, DateTime now) {
  final slots = alarmSlots(plan);
  // A window that crosses midnight may have started yesterday.
  for (var dayOffset = -1; dayOffset <= 1; dayOffset++) {
    final alarms = [
      for (final slot in slots)
        PlannedAlarm(
          // Built from wall-clock parts so a clock change keeps the times.
          DateTime(
            now.year,
            now.month,
            now.day + dayOffset,
            0,
            plan.startMinutes + slot.offsetMinutes,
          ),
          isExtra: slot.isExtra,
        ),
    ].where((alarm) => alarm.time.isAfter(now)).toList();
    if (alarms.isNotEmpty) return alarms;
  }
  return const [];
}
