import 'package:flutter_test/flutter_test.dart';
import 'package:nimbo/domain/alarm_plan.dart';
import 'package:nimbo/domain/mascot_mood.dart';

void main() {
  // 9:00 to 10:30: thirds of 30 minutes.
  const plan = AlarmPlan.initial;
  final deadline = DateTime(2026, 12, 18, 10, 30);

  MascotMood at(int hour, int minute, {AlarmPlan plan = plan}) => mascotMood(
    plan: plan,
    deadline: deadline,
    now: DateTime(2026, 12, 18, hour, minute),
  );

  test('calm until the window starts', () {
    expect(at(3, 0), MascotMood.calm);
    expect(at(8, 59), MascotMood.calm);
  });

  test('happy for the first third of the window', () {
    expect(at(9, 0), MascotMood.happy);
    expect(at(9, 29), MascotMood.happy);
  });

  test('sad for the second third', () {
    expect(at(9, 30), MascotMood.sad);
    expect(at(9, 59), MascotMood.sad);
  });

  test('mad for the last third, up to the last alarm', () {
    expect(at(10, 0), MascotMood.mad);
    expect(at(10, 30), MascotMood.mad);
  });

  test('calm once the last alarm has gone', () {
    expect(at(10, 31), MascotMood.calm);
  });

  test('one alarm alone has no moods', () {
    expect(at(9, 45, plan: plan.copyWith(single: true)), MascotMood.calm);
  });

  test('a window with no length has no moods', () {
    expect(
      at(10, 30, plan: plan.copyWith(startMinutes: 630, endMinutes: 630)),
      MascotMood.calm,
    );
  });

  test('the values are the ones the Rive file expects', () {
    expect(MascotMood.values.map((mood) => mood.value), [0, 1, 2, 3]);
  });
}
