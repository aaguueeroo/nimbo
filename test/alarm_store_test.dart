import 'package:nimbo/data/alarm_store.dart';
import 'package:nimbo/domain/alarm_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a first launch starts from the defaults, alarms off', () async {
    SharedPreferences.setMockInitialValues({});
    final saved = await AlarmStore().load();
    expect(saved.plan, AlarmPlan.initial);
    expect(saved.scheduled, isEmpty);
  });

  test('the plan and the alarms set come back as saved', () async {
    SharedPreferences.setMockInitialValues({});
    const plan = AlarmPlan(
      startMinutes: 23 * 60 + 50,
      endMinutes: 10,
      intervalMinutes: 20,
      extraAtEnd: true,
    );
    final store = AlarmStore();
    await store.savePlan(plan);
    await store.saveScheduled([
      PlannedAlarm(DateTime(2026, 12, 19, 9)),
      PlannedAlarm(DateTime(2026, 12, 19, 9, 7), isExtra: true),
    ]);

    final saved = await AlarmStore().load();
    expect(saved.plan, plan);
    expect(saved.scheduled.map((a) => a.time), [
      DateTime(2026, 12, 19, 9),
      DateTime(2026, 12, 19, 9, 7),
    ]);
    expect(saved.scheduled.map((a) => a.isExtra), [false, true]);
  });

  test('saving no alarms clears the ones saved', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AlarmStore();
    await store.saveScheduled([PlannedAlarm(DateTime(2026, 12, 19, 9))]);
    await store.saveScheduled(const []);
    expect((await store.load()).scheduled, isEmpty);
  });

  for (final broken in ['', 'not json', '[]', '{"start": "x"}', 'null', '42']) {
    test('an unreadable plan ("$broken") falls back to the defaults', () async {
      SharedPreferences.setMockInitialValues({'plan': broken});
      final saved = await AlarmStore().load();
      expect(saved.plan, AlarmPlan.initial);
    });
  }

  for (final broken in ['', '{', '{}', '[1, 2]', '[{"t": "soon"}]', '[{}]']) {
    test('unreadable alarms ("$broken") count as alarms off', () async {
      SharedPreferences.setMockInitialValues({
        'plan': '{"start": 60, "end": 120, "interval": 30, "extra": false}',
        'scheduled': broken,
      });
      final saved = await AlarmStore().load();
      expect(saved.scheduled, isEmpty);
      expect(saved.plan.startMinutes, 60);
    });
  }
}
