import 'dart:async';

import 'package:nimbo/alarm_controller.dart';
import 'package:nimbo/data/alarm_store.dart';
import 'package:nimbo/domain/alarm_plan.dart';
import 'package:nimbo/domain/mascot_mood.dart';
import 'package:nimbo/platform/alarm_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeScheduler implements AlarmScheduler {
  bool allowed = true;
  bool fail = false;
  bool failCancel = false;
  bool failCount = false;
  List<DateTime> pending = [];
  int scheduleCalls = 0;
  AlarmTexts? lastTexts;

  /// When set, schedule() waits for it, like a slow system.
  Completer<void>? gate;

  int permissionRequests = 0;
  bool failPermission = false;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    if (failPermission) throw Exception('no');
    return allowed;
  }

  @override
  Future<void> schedule(List<DateTime> times, AlarmTexts texts) async {
    scheduleCalls++;
    lastTexts = texts;
    pending = [];
    await gate?.future;
    if (fail) throw Exception('no');
    pending = times;
  }

  @override
  Future<void> cancelAll() async {
    if (failCancel) throw Exception('no');
    pending = [];
  }

  @override
  Future<int> pendingCount() async {
    if (failCount) throw Exception('no');
    return pending.length;
  }

  bool ringing = false;

  @override
  Future<bool> isRinging() async => ringing;

  int settingsOpened = 0;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  late FakeScheduler scheduler;
  late DateTime now;

  AlarmController build() => AlarmController(
    scheduler: scheduler,
    store: AlarmStore(),
    clock: () => now,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scheduler = FakeScheduler();
    now = DateTime(2026, 12, 18, 23);
  });

  test('turning on sets one system alarm per time of the plan', () async {
    final controller = build();
    await controller.load();
    expect(controller.active, isFalse);
    expect(controller.alarms, hasLength(7));

    await controller.turnOn();

    expect(controller.active, isTrue);
    expect(scheduler.pending, hasLength(7));
    expect(scheduler.pending.first, DateTime(2026, 12, 19, 9));
    expect(scheduler.pending.last, DateTime(2026, 12, 19, 10, 30));
  });

  test('turning off cancels them', () async {
    final controller = build();
    await controller.load();
    await controller.turnOn();
    await controller.turnOff();
    expect(controller.active, isFalse);
    expect(scheduler.pending, isEmpty);
  });

  test('without permission nothing is set and the screen says why', () async {
    scheduler.allowed = false;
    final controller = build();
    await controller.load();
    await controller.turnOn();
    expect(controller.active, isFalse);
    expect(controller.issue, AlarmIssue.permissionDenied);
    expect(scheduler.scheduleCalls, 0);
  });

  test('a failure leaves the alarms off', () async {
    scheduler.fail = true;
    final controller = build();
    await controller.load();
    await controller.turnOn();
    expect(controller.active, isFalse);
    expect(controller.issue, AlarmIssue.failed);
  });

  test('alarms that are on follow changes to the plan', () async {
    final controller = build();
    await controller.load();
    await controller.turnOn();

    controller.updatePlan(controller.plan.copyWith(extraAtEnd: true));
    await pumpEventQueue();

    expect(scheduler.pending, hasLength(8));
    expect(scheduler.pending[6], DateTime(2026, 12, 19, 10, 22));
    expect(controller.alarms[6].isExtra, isTrue);
  });

  test('changing the plan while off sets nothing', () async {
    final controller = build();
    await controller.load();
    controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
    await pumpEventQueue();
    expect(scheduler.scheduleCalls, 0);
    expect(controller.alarms, hasLength(4));
  });

  test('the plan and the alarms survive a restart', () async {
    final first = build();
    await first.load();
    first.updatePlan(first.plan.copyWith(intervalMinutes: 30));
    await first.turnOn();

    final second = build();
    await second.load();
    expect(second.plan.intervalMinutes, 30);
    expect(second.active, isTrue);
    expect(second.alarms, hasLength(4));
  });

  test('the alarms switch off once the last one has rung', () async {
    final controller = build();
    await controller.load();
    await controller.turnOn();

    now = DateTime(2026, 12, 19, 10, 16);
    await controller.refresh();
    expect(controller.active, isTrue);
    expect(controller.alarms, hasLength(1));

    now = DateTime(2026, 12, 19, 10, 31);
    await controller.refresh();
    expect(controller.active, isFalse);
  });

  test('"I\'m awake" on the ringing screen switches them off', () async {
    final controller = build();
    await controller.load();
    await controller.turnOn();

    scheduler.pending = []; // Cancelled by the system button, outside the app.
    await controller.refresh();

    expect(controller.active, isFalse);
  });

  test('too many alarms are refused', () async {
    final controller = build();
    await controller.load();
    controller.updatePlan(
      const AlarmPlan(
        startMinutes: 0,
        endMinutes: 12 * 60,
        intervalMinutes: 5,
        extraAtEnd: false,
      ),
    );
    expect(controller.tooMany, isTrue);
    await controller.turnOn();
    expect(controller.active, isFalse);
    expect(scheduler.scheduleCalls, 0);
  });

  group('edge cases', () {
    test('turning on mid-window sets only the alarms left', () async {
      now = DateTime(2026, 12, 18, 9, 50);
      final controller = build();
      await controller.load();
      await controller.turnOn();
      expect(scheduler.pending, [
        DateTime(2026, 12, 18, 10),
        DateTime(2026, 12, 18, 10, 15),
        DateTime(2026, 12, 18, 10, 30),
      ]);
    });

    test('no alarm is ever set in the past', () async {
      for (var minute = 0; minute < 24 * 60; minute += 7) {
        SharedPreferences.setMockInitialValues({});
        scheduler = FakeScheduler();
        now = DateTime(2026, 12, 18, 0, minute, 30);
        final controller = build();
        await controller.load();
        await controller.turnOn();
        expect(scheduler.pending, isNotEmpty);
        expect(scheduler.pending.every((t) => t.isAfter(now)), isTrue);
      }
    });

    test('the ringing screen gets the words of the screen', () async {
      final controller = build();
      await controller.load();
      controller.texts = const AlarmTexts(
        title: 'Hora de despertarse',
        stop: 'Parar',
        awake: 'Ya desperté',
      );
      await controller.turnOn();
      expect(scheduler.lastTexts!.title, 'Hora de despertarse');
      expect(scheduler.lastTexts!.awake, 'Ya desperté');
    });

    test('a second tap while the alarms are being set does nothing', () async {
      scheduler.gate = Completer();
      final controller = build();
      await controller.load();
      final first = controller.turnOn();
      await pumpEventQueue();
      expect(controller.busy, isTrue);
      await controller.turnOn();
      scheduler.gate!.complete();
      await first;
      expect(scheduler.scheduleCalls, 1);
      expect(controller.busy, isFalse);
      expect(controller.active, isTrue);
    });

    test('quick changes end with the alarms of the last plan', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();

      scheduler.gate = Completer();
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 5));
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 60));
      controller.updatePlan(controller.plan.copyWith(extraAtEnd: true));
      scheduler.gate!.complete();
      await pumpEventQueue();

      // 9:00, 10:00, 10:15 (extra), 10:30.
      expect(scheduler.pending, [
        DateTime(2026, 12, 19, 9),
        DateTime(2026, 12, 19, 10),
        DateTime(2026, 12, 19, 10, 15),
        DateTime(2026, 12, 19, 10, 30),
      ]);
      expect(controller.alarms.map((a) => a.time), scheduler.pending);
      // One run in flight, one more for everything that came after.
      expect(scheduler.scheduleCalls, 3);
    });

    test('a plan changed while turning on is the one that is set', () async {
      scheduler.gate = Completer();
      final controller = build();
      await controller.load();
      final turningOn = controller.turnOn();
      await pumpEventQueue();
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
      scheduler.gate!.complete();
      await turningOn;
      await pumpEventQueue();
      expect(scheduler.pending, hasLength(4));
      expect(controller.alarms, hasLength(4));
    });

    test('turning off while they are being set leaves nothing set', () async {
      scheduler.gate = Completer();
      final controller = build();
      await controller.load();
      final turningOn = controller.turnOn();
      await pumpEventQueue();
      await controller.turnOff();
      scheduler.gate!.complete();
      await turningOn;
      await pumpEventQueue();
      expect(controller.active, isFalse);
      expect(scheduler.pending, isEmpty);

      final restarted = build();
      await restarted.load();
      expect(restarted.active, isFalse);
    });

    test('changing the plan after turning off sets nothing', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      await controller.turnOff();
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 5));
      await pumpEventQueue();
      expect(scheduler.scheduleCalls, 1);
      expect(scheduler.pending, isEmpty);
    });

    test('a change to too many alarms while on turns them off', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      controller.updatePlan(
        const AlarmPlan(
          startMinutes: 0,
          endMinutes: 12 * 60,
          intervalMinutes: 5,
          extraAtEnd: false,
        ),
      );
      await pumpEventQueue();
      expect(controller.active, isFalse);
      expect(scheduler.pending, isEmpty);
    });

    test('exactly the most alarms allowed is accepted', () async {
      final controller = build();
      await controller.load();
      // 59 gaps of 5 minutes: 60 alarms.
      controller.updatePlan(
        const AlarmPlan(
          startMinutes: 0,
          endMinutes: 59 * 5,
          intervalMinutes: 5,
          extraAtEnd: false,
        ),
      );
      expect(controller.tooMany, isFalse);
      controller.updatePlan(controller.plan.copyWith(extraAtEnd: true));
      expect(controller.tooMany, isTrue);
    });

    test('a failure while changing the plan turns them off, says so', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      scheduler.fail = true;
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
      await pumpEventQueue();
      expect(controller.active, isFalse);
      expect(controller.issue, AlarmIssue.failed);
      expect(scheduler.pending, isEmpty);
    });

    test('a problem is cleared by the next change or success', () async {
      scheduler.fail = true;
      final controller = build();
      await controller.load();
      await controller.turnOn();
      expect(controller.issue, AlarmIssue.failed);
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
      expect(controller.issue, isNull);

      scheduler.allowed = false;
      await controller.turnOn();
      expect(controller.issue, AlarmIssue.permissionDenied);
      scheduler
        ..allowed = true
        ..fail = false;
      await controller.turnOn();
      expect(controller.issue, isNull);
      expect(controller.active, isTrue);
    });

    test('if cancelling fails, the screen says so', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      scheduler.failCancel = true;
      await controller.turnOff();
      expect(controller.active, isFalse);
      expect(controller.issue, AlarmIssue.failed);
    });

    test('if the system cannot be asked, the alarms stay as known', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      scheduler.failCount = true;
      await controller.refresh();
      expect(controller.active, isTrue);
      expect(controller.alarms, hasLength(7));
    });

    test('opening after the last alarm has rung starts switched off', () async {
      final first = build();
      await first.load();
      await first.turnOn();

      now = DateTime(2026, 12, 19, 12);
      final second = build();
      await second.load();
      expect(second.active, isFalse);
      // And it shows the next window again.
      expect(second.alarms.first.time, DateTime(2026, 12, 20, 9));
    });

    test('opening after the system lost the alarms starts off', () async {
      final first = build();
      await first.load();
      await first.turnOn();
      scheduler.pending = [];

      final second = build();
      await second.load();
      expect(second.active, isFalse);
    });

    test(
      'alarms left over from an older run are replaced, not added',
      () async {
        scheduler.pending = [DateTime(2026, 12, 19, 6)];
        final controller = build();
        await controller.load();
        await controller.turnOn();
        expect(scheduler.pending, hasLength(7));
        expect(scheduler.pending, isNot(contains(DateTime(2026, 12, 19, 6))));
      },
    );

    test('the same plan again changes nothing', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      controller.updatePlan(controller.plan.copyWith());
      await pumpEventQueue();
      expect(scheduler.scheduleCalls, 1);
    });

    test('a window across midnight is set on both days', () async {
      final controller = build();
      await controller.load();
      controller.updatePlan(
        const AlarmPlan(
          startMinutes: 23 * 60 + 45,
          endMinutes: 15,
          intervalMinutes: 15,
          extraAtEnd: true,
        ),
      );
      await controller.turnOn();
      expect(scheduler.pending, [
        DateTime(2026, 12, 18, 23, 45),
        DateTime(2026, 12, 19),
        DateTime(2026, 12, 19, 0, 7),
        DateTime(2026, 12, 19, 0, 15),
      ]);
    });
  });

  group('permission', () {
    test('is asked for as soon as the app starts', () async {
      final controller = build();
      expect(scheduler.permissionRequests, 0);
      await controller.load();
      expect(scheduler.permissionRequests, 1);
      expect(controller.issue, isNull);
      expect(scheduler.scheduleCalls, 0);
    });

    test('refused at the start: the screen says so before any tap', () async {
      scheduler.allowed = false;
      final controller = build();
      await controller.load();
      expect(controller.issue, AlarmIssue.permissionDenied);
      expect(controller.active, isFalse);
    });

    test('the notice stays while the plan changes', () async {
      scheduler.allowed = false;
      final controller = build();
      await controller.load();
      controller.updatePlan(controller.plan.copyWith(intervalMinutes: 30));
      expect(controller.issue, AlarmIssue.permissionDenied);
    });

    test('allowed later in Settings: the notice goes on return', () async {
      scheduler.allowed = false;
      final controller = build();
      await controller.load();
      scheduler.allowed = true;
      await controller.checkPermission();
      expect(controller.issue, isNull);
      await controller.turnOn();
      expect(controller.active, isTrue);
    });

    test('taken away later in Settings: the notice shows on return', () async {
      final controller = build();
      await controller.load();
      scheduler.allowed = false;
      await controller.checkPermission();
      expect(controller.issue, AlarmIssue.permissionDenied);
    });

    test('if asking fails at the start, the app still opens', () async {
      scheduler.failPermission = true;
      final controller = build();
      await controller.load();
      expect(controller.loaded, isTrue);
      expect(controller.issue, isNull);
      await controller.turnOn();
      expect(controller.issue, AlarmIssue.failed);
      expect(controller.active, isFalse);
    });

    test('asking at the start does not disturb alarms already set', () async {
      final first = build();
      await first.load();
      await first.turnOn();
      final second = build();
      await second.load();
      expect(second.active, isTrue);
      expect(scheduler.scheduleCalls, 1);
      expect(scheduler.pending, hasLength(7));
    });
  });

  group('one alarm', () {
    test('sets a single system alarm', () async {
      final controller = build();
      await controller.load();
      controller.updatePlan(controller.plan.copyWith(single: true));
      expect(controller.alarms, hasLength(1));
      await controller.turnOn();
      expect(scheduler.pending, [DateTime(2026, 12, 19, 9)]);
    });

    test('switching mode while on swaps the alarms set', () async {
      final controller = build();
      await controller.load();
      await controller.turnOn();
      expect(scheduler.pending, hasLength(7));

      controller.updatePlan(controller.plan.copyWith(single: true));
      await pumpEventQueue();
      expect(scheduler.pending, [DateTime(2026, 12, 19, 9)]);
      expect(controller.active, isTrue);

      controller.updatePlan(controller.plan.copyWith(single: false));
      await pumpEventQueue();
      expect(scheduler.pending, hasLength(7));
    });

    test('is never too many, even over a plan that would be', () async {
      final controller = build();
      await controller.load();
      controller.updatePlan(
        const AlarmPlan(
          startMinutes: 0,
          endMinutes: 12 * 60,
          intervalMinutes: 5,
          extraAtEnd: false,
          single: true,
        ),
      );
      expect(controller.tooMany, isFalse);
      await controller.turnOn();
      expect(scheduler.pending, hasLength(1));
    });

    test('switches off after it has rung, and the mode is kept', () async {
      final controller = build();
      await controller.load();
      controller.updatePlan(controller.plan.copyWith(single: true));
      await controller.turnOn();
      now = DateTime(2026, 12, 19, 9, 1);
      await controller.refresh();
      expect(controller.active, isFalse);

      final restarted = build();
      await restarted.load();
      expect(restarted.plan.single, isTrue);
      expect(restarted.alarms.single.time, DateTime(2026, 12, 20, 9));
    });
  });

  test(
    'the mood follows the clock through the window while alarms are set',
    () async {
      final controller = build();
      await controller.load();
      expect(controller.mood, MascotMood.calm);

      // 9:00 to 10:30, set the night before.
      await controller.turnOn();
      expect(controller.mood, MascotMood.calm);

      now = DateTime(2026, 12, 19, 9, 5);
      await controller.refresh();
      expect(controller.mood, MascotMood.happy);

      now = DateTime(2026, 12, 19, 9, 40);
      await controller.refresh();
      expect(controller.mood, MascotMood.sad);

      now = DateTime(2026, 12, 19, 10, 10);
      await controller.refresh();
      expect(controller.mood, MascotMood.mad);

      scheduler.ringing = true;
      await controller.refresh();
      expect(controller.mood, MascotMood.calm);
      scheduler.ringing = false;

      await controller.turnOff();
      expect(controller.mood, MascotMood.calm);
    },
  );
}
