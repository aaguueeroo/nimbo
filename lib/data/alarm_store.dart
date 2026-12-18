import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/alarm_plan.dart';

/// What the app remembers between launches.
class SavedState {
  const SavedState({required this.plan, required this.scheduled});

  final AlarmPlan plan;

  /// The alarms handed to the system; empty when the alarms are off.
  final List<PlannedAlarm> scheduled;
}

class AlarmStore {
  static const _planKey = 'plan';
  static const _scheduledKey = 'scheduled';

  Future<SavedState> load() async {
    final prefs = await SharedPreferences.getInstance();
    var plan = AlarmPlan.initial;
    var scheduled = const <PlannedAlarm>[];
    try {
      final planJson = prefs.getString(_planKey);
      if (planJson != null) {
        plan = AlarmPlan.fromJson(
          (jsonDecode(planJson) as Map).cast<String, Object?>(),
        );
      }
      final scheduledJson = prefs.getString(_scheduledKey);
      if (scheduledJson != null) {
        scheduled = [
          for (final item in jsonDecode(scheduledJson) as List)
            PlannedAlarm(
              DateTime.fromMillisecondsSinceEpoch((item as Map)['t'] as int),
              isExtra: item['x'] == true,
            ),
        ];
      }
    } on Object {
      // Unreadable data: start again from the defaults.
    }
    return SavedState(plan: plan, scheduled: scheduled);
  }

  Future<void> savePlan(AlarmPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_planKey, jsonEncode(plan.toJson()));
  }

  Future<void> saveScheduled(List<PlannedAlarm> scheduled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _scheduledKey,
      jsonEncode([
        for (final alarm in scheduled)
          {'t': alarm.time.millisecondsSinceEpoch, 'x': alarm.isExtra},
      ]),
    );
  }
}
