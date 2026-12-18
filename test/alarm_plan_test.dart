import 'package:nimbo/domain/alarm_plan.dart';
import 'package:flutter_test/flutter_test.dart';

AlarmPlan plan(String start, String end, int interval, {bool extra = false}) {
  int minutes(String hhmm) {
    final parts = hhmm.split(':').map(int.parse).toList();
    return parts[0] * 60 + parts[1];
  }

  return AlarmPlan(
    startMinutes: minutes(start),
    endMinutes: minutes(end),
    intervalMinutes: interval,
    extraAtEnd: extra,
  );
}

String clock(int startMinutes, AlarmSlot slot) {
  final total = (startMinutes + slot.offsetMinutes) % AlarmPlan.minutesPerDay;
  final h = total ~/ 60, m = total % 60;
  return '$h:${m.toString().padLeft(2, '0')}${slot.isExtra ? '*' : ''}';
}

List<String> times(AlarmPlan p) =>
    alarmSlots(p).map((s) => clock(p.startMinutes, s)).toList();

void main() {
  group('alarmSlots', () {
    test('9:00 to 10:30 every 15 minutes', () {
      expect(times(plan('9:00', '10:30', 15)), [
        '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:30', //
      ]);
    });

    test('the extra alarm halves the last gap', () {
      expect(times(plan('9:00', '10:30', 15, extra: true)), [
        '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:22*', '10:30', //
      ]);
    });

    test('always rings at the end, even off the interval', () {
      expect(times(plan('9:00', '10:20', 15)), [
        '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:20', //
      ]);
      expect(times(plan('9:00', '10:20', 15, extra: true)), [
        '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:17*', '10:20', //
      ]);
    });

    test('a window shorter than the interval rings at both ends', () {
      expect(times(plan('9:00', '9:10', 15)), ['9:00', '9:10']);
      expect(times(plan('9:00', '9:10', 15, extra: true)), [
        '9:00', '9:05*', '9:10', //
      ]);
    });

    test('same start and end is a single alarm', () {
      expect(times(plan('9:00', '9:00', 15, extra: true)), ['9:00']);
    });

    test('no extra alarm in a one-minute gap', () {
      expect(times(plan('9:00', '9:01', 15, extra: true)), ['9:00', '9:01']);
    });

    test('a window can cross midnight', () {
      expect(times(plan('23:30', '0:30', 30)), ['23:30', '0:00', '0:30']);
    });
  });

  group('upcomingAlarms', () {
    final p = plan('9:00', '10:30', 15, extra: true);

    test('in the evening, all alarms are tomorrow', () {
      final alarms = upcomingAlarms(p, DateTime(2026, 12, 18, 23));
      expect(alarms, hasLength(8));
      expect(alarms.first.time, DateTime(2026, 12, 19, 9));
      expect(alarms.last.time, DateTime(2026, 12, 19, 10, 30));
      expect(alarms[6].isExtra, isTrue);
      expect(alarms[6].time, DateTime(2026, 12, 19, 10, 22));
    });

    test('before the window, all alarms are today', () {
      final alarms = upcomingAlarms(p, DateTime(2026, 12, 18, 7));
      expect(alarms.first.time, DateTime(2026, 12, 18, 9));
      expect(alarms, hasLength(8));
    });

    test('during the window, only the alarms left today', () {
      final alarms = upcomingAlarms(p, DateTime(2026, 12, 18, 10, 16));
      expect(alarms.map((a) => a.time), [
        DateTime(2026, 12, 18, 10, 22),
        DateTime(2026, 12, 18, 10, 30),
      ]);
    });

    test('an alarm at this exact minute is already past', () {
      final alarms = upcomingAlarms(p, DateTime(2026, 12, 18, 10, 30));
      expect(alarms.first.time, DateTime(2026, 12, 19, 9));
    });

    test('a window that started yesterday night is still under way', () {
      final night = plan('23:30', '0:30', 30);
      final alarms = upcomingAlarms(night, DateTime(2026, 12, 18, 0, 10));
      expect(alarms.map((a) => a.time), [DateTime(2026, 12, 18, 0, 30)]);
    });

    test('month ends roll over', () {
      final alarms = upcomingAlarms(p, DateTime(2026, 12, 31, 23));
      expect(alarms.first.time, DateTime(2027, 1, 1, 9));
    });
  });

  test('a plan survives a round trip through JSON', () {
    final p = plan('7:05', '8:00', 10, extra: true);
    expect(AlarmPlan.fromJson(p.toJson()), p);
    expect(AlarmPlan.fromJson(const {'start': -4}), AlarmPlan.initial);
  });

  group('every plan', () {
    // All combinations: 48 starts x 60 lengths x 7 intervals x 2.
    final plans = [
      for (var start = 0; start < 1440; start += 30)
        for (final length in [
          0, 1, 2, 3, 4, 5, 6, 9, 10, 11, 14, 15, 16, 29, 30, 31, 44, 45, 59, //
          60, 61, 89, 90, 91, 119, 120, 121, 179, 180, 239, 240, 299, 300,
          359, 360, 479, 480, 599, 600, 719, 720, 721, 899, 900, 1079, 1080,
          1199, 1200, 1319, 1320, 1380, 1410, 1425, 1430, 1435, 1436, 1437,
          1438, 1439,
        ])
          for (final interval in [5, 10, 15, 20, 30, 60, 7])
            for (final extra in [false, true])
              AlarmPlan(
                startMinutes: start,
                endMinutes: (start + length) % 1440,
                intervalMinutes: interval,
                extraAtEnd: extra,
              ),
    ];

    test('starts at the start, ends at the end, in order, no repeats', () {
      for (final p in plans) {
        final offsets = alarmSlots(p).map((s) => s.offsetMinutes).toList();
        expect(offsets.first, 0);
        expect(offsets.last, p.windowMinutes);
        for (var i = 1; i < offsets.length; i++) {
          expect(offsets[i], greaterThan(offsets[i - 1]), reason: '$offsets');
        }
      }
    });

    test('never leaves a gap longer than the interval', () {
      for (final p in plans) {
        final offsets = alarmSlots(p).map((s) => s.offsetMinutes).toList();
        for (var i = 1; i < offsets.length; i++) {
          expect(
            offsets[i] - offsets[i - 1],
            lessThanOrEqualTo(p.intervalMinutes),
          );
        }
      }
    });

    test('has one alarm per interval, plus the end', () {
      for (final p in plans.where((p) => !p.extraAtEnd)) {
        final expected = (p.windowMinutes / p.intervalMinutes).ceil() + 1;
        expect(alarmSlots(p), hasLength(p.windowMinutes == 0 ? 1 : expected));
        expect(alarmSlots(p).any((s) => s.isExtra), isFalse);
      }
    });

    test('the extra alarm is one, second to last, halfway (rounded down)', () {
      for (final p in plans.where((p) => p.extraAtEnd)) {
        final withExtra = alarmSlots(p);
        final without = alarmSlots(p.copyWith(extraAtEnd: false));
        final extras = withExtra.where((s) => s.isExtra).toList();
        final lastGap = without.length < 2
            ? 0
            : without.last.offsetMinutes -
                  without[without.length - 2].offsetMinutes;
        if (lastGap < 2) {
          expect(extras, isEmpty);
          expect(withExtra, hasLength(without.length));
        } else {
          expect(extras, hasLength(1));
          expect(withExtra, hasLength(without.length + 1));
          expect(withExtra[withExtra.length - 2].isExtra, isTrue);
          expect(
            extras.single.offsetMinutes,
            without[without.length - 2].offsetMinutes + lastGap ~/ 2,
          );
        }
        // The other alarms do not move.
        expect(
          withExtra.where((s) => !s.isExtra).map((s) => s.offsetMinutes),
          without.map((s) => s.offsetMinutes),
        );
      }
    });

    test('upcoming alarms are in the future, in order, within a day', () {
      for (final p in plans.where((p) => p.startMinutes % 180 == 0)) {
        for (final now in [
          DateTime(2026, 12, 18),
          DateTime(2026, 12, 18, 8, 59, 59),
          DateTime(2026, 12, 18, 12, 0, 1),
          DateTime(2026, 12, 18, 23, 59, 59, 999),
        ]) {
          final alarms = upcomingAlarms(p, now);
          expect(alarms, isNotEmpty);
          expect(alarms.first.time.isAfter(now), isTrue);
          expect(
            alarms.last.time.difference(now),
            lessThanOrEqualTo(const Duration(hours: 49)),
          );
          for (var i = 1; i < alarms.length; i++) {
            expect(alarms[i].time.isAfter(alarms[i - 1].time), isTrue);
          }
          // The last alarm is always the end of the window.
          expect(
            alarms.last.time.hour * 60 + alarms.last.time.minute,
            p.endMinutes,
          );
        }
      }
    });
  });

  group('more edges of upcomingAlarms', () {
    test('one second before an alarm, it still rings', () {
      final alarms = upcomingAlarms(
        plan('9:00', '10:30', 15),
        DateTime(2026, 12, 18, 10, 29, 59),
      );
      expect(alarms.single.time, DateTime(2026, 12, 18, 10, 30));
    });

    test('a single alarm at this exact minute moves to tomorrow', () {
      final single = plan('9:00', '9:00', 15);
      expect(
        upcomingAlarms(single, DateTime(2026, 12, 18, 8, 59)).single.time,
        DateTime(2026, 12, 18, 9),
      );
      expect(
        upcomingAlarms(single, DateTime(2026, 12, 18, 9)).single.time,
        DateTime(2026, 12, 19, 9),
      );
    });

    test('across midnight: before, during and after the window', () {
      final night = plan('23:30', '0:30', 30, extra: true);
      expect(
        upcomingAlarms(night, DateTime(2026, 12, 18, 20)).map((a) => a.time),
        [
          DateTime(2026, 12, 18, 23, 30),
          DateTime(2026, 12, 19),
          DateTime(2026, 12, 19, 0, 15),
          DateTime(2026, 12, 19, 0, 30),
        ],
      );
      expect(
        upcomingAlarms(night, DateTime(2026, 12, 18, 23, 40)).first.time,
        DateTime(2026, 12, 19),
      );
      expect(
        upcomingAlarms(night, DateTime(2026, 12, 19, 0, 31)).first.time,
        DateTime(2026, 12, 19, 23, 30),
      );
    });

    test('an almost full-day window', () {
      final long = plan('9:00', '8:59', 60);
      final alarms = upcomingAlarms(long, DateTime(2026, 12, 18, 8, 59, 30));
      // Yesterday's window ended half a minute ago: the next starts at 9:00.
      expect(alarms.first.time, DateTime(2026, 12, 18, 9));
      expect(alarms.last.time, DateTime(2026, 12, 19, 8, 59));
      expect(alarms, hasLength(25));
    });

    test('the leap day', () {
      final alarms = upcomingAlarms(
        plan('9:00', '10:30', 15),
        DateTime(2028, 2, 28, 23),
      );
      expect(alarms.first.time, DateTime(2028, 2, 29, 9));
    });

    test('every night of two years keeps the clock times, also when the '
        'clocks change', () {
      final p = plan('9:00', '10:30', 15, extra: true);
      const expected = [540, 555, 570, 585, 600, 615, 622, 630];
      for (var day = 0; day < 731; day++) {
        final evening = DateTime(2026, 1, 1 + day, 23);
        final alarms = upcomingAlarms(p, evening);
        final morning = DateTime(2026, 1, 2 + day);
        expect(alarms.map((a) => a.time.hour * 60 + a.time.minute), expected);
        for (final alarm in alarms) {
          expect(
            [alarm.time.year, alarm.time.month, alarm.time.day],
            [morning.year, morning.month, morning.day],
          );
        }
      }
    });
  });

  group('saved plans', () {
    test('broken values fall back to the defaults', () {
      expect(
        AlarmPlan.fromJson(const {
          'start': 'nine',
          'end': 1440,
          'interval': 0,
          'extra': 'yes',
        }),
        AlarmPlan.initial,
      );
      expect(
        AlarmPlan.fromJson(const {'interval': -5}).intervalMinutes,
        AlarmPlan.initial.intervalMinutes,
      );
      expect(AlarmPlan.fromJson(const {}), AlarmPlan.initial);
    });

    test('good values are kept next to broken ones', () {
      final p = AlarmPlan.fromJson(const {'start': 0, 'end': 1439, 'extra': 3});
      expect(p.startMinutes, 0);
      expect(p.endMinutes, 1439);
      expect(p.extraAtEnd, isFalse);
    });

    test('equal plans are equal', () {
      expect(plan('9:00', '10:30', 15), AlarmPlan.initial);
      expect(plan('9:00', '10:30', 15).hashCode, AlarmPlan.initial.hashCode);
      expect(plan('9:00', '10:30', 15, extra: true), isNot(AlarmPlan.initial));
    });
  });

  group('one alarm', () {
    final one = plan('9:00', '10:30', 15, extra: true).copyWith(single: true);

    test('rings once, at the start, whatever the rest of the plan says', () {
      expect(times(one), ['9:00']);
      expect(times(one.copyWith(intervalMinutes: 5, endMinutes: 0)), ['9:00']);
    });

    test('rings today if still to come, otherwise tomorrow', () {
      expect(
        upcomingAlarms(one, DateTime(2026, 12, 18, 8, 59, 59)).single.time,
        DateTime(2026, 12, 18, 9),
      );
      expect(
        upcomingAlarms(one, DateTime(2026, 12, 18, 9)).single.time,
        DateTime(2026, 12, 19, 9),
      );
      expect(
        upcomingAlarms(one, DateTime(2026, 12, 31, 23, 59)).single.time,
        DateTime(2027, 1, 1, 9),
      );
    });

    test('at any minute of the day there is exactly one, within a day', () {
      for (var start = 0; start < 1440; start += 13) {
        final p = one.copyWith(startMinutes: start);
        for (var minute = 0; minute < 1440; minute += 17) {
          final now = DateTime(2026, 12, 18, 0, minute, 30);
          final alarm = upcomingAlarms(p, now).single;
          expect(alarm.time.isAfter(now), isTrue);
          expect(
            alarm.time.difference(now),
            lessThanOrEqualTo(const Duration(hours: 25)),
          );
          expect(alarm.time.hour * 60 + alarm.time.minute, start);
          expect(alarm.isExtra, isFalse);
        }
      }
    });

    test('going back to several alarms brings the window back', () {
      expect(times(one.copyWith(single: false)), [
        '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:22*', '10:30', //
      ]);
    });

    test('the mode is saved, and old saved plans mean several alarms', () {
      expect(AlarmPlan.fromJson(one.toJson()), one);
      expect(AlarmPlan.fromJson(one.toJson()).single, isTrue);
      expect(AlarmPlan.fromJson(const {'start': 60}).single, isFalse);
      expect(AlarmPlan.fromJson(const {'single': 'yes'}).single, isFalse);
      expect(one, isNot(one.copyWith(single: false)));
    });
  });
}
