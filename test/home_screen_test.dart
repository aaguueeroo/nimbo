import 'package:nimbo/alarm_controller.dart';
import 'package:nimbo/data/alarm_store.dart';
import 'package:nimbo/domain/alarm_plan.dart';
import 'package:nimbo/main.dart';
import 'package:nimbo/sky_controller.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm_controller_test.dart' show FakeScheduler;

void main() {
  late FakeScheduler scheduler;

  Future<AlarmController> open(
    WidgetTester tester, {
    Locale? locale,
    AlarmPlan? plan,

    /// Scrolled down to the alarm details, past the mascot.
    bool details = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    scheduler = FakeScheduler();
    final controller = AlarmController(
      scheduler: scheduler,
      store: AlarmStore(),
      clock: () => DateTime(2026, 12, 18, 23),
    );
    await tester.runAsync(controller.load);
    if (plan != null) controller.updatePlan(plan);
    if (locale != null) tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      NimboApp(
        controller: controller,
        sky: SkyController(clock: () => DateTime(2026, 12, 18, 23)),
      ),
    );
    await tester.pump();
    if (details) await tester.showDetails();
    return controller;
  }

  testWidgets('in Spanish, with a 24-hour clock', (tester) async {
    await open(tester, locale: const Locale('es'));
    expect(find.text('¿Cuándo quieres despertarte?'), findsOneWidget);
    expect(find.textContaining('7 alarmas'), findsOneWidget);
    expect(find.text('10:30'), findsNWidgets(2));
    await tester.tap(find.bySemanticsLabel('Poner alarmas'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Dulces sueños'), findsOneWidget);
    expect(scheduler.lastTexts!.title, 'Hora de despertarse');
  });

  testWidgets('a tap on the moon brings the day, and another the night', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Switch to the day sky'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Switch to the night sky'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Switch to the night sky'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Switch to the day sky'), findsOneWidget);
  });

  testWidgets('opens on the mascot alone; the times lead to the details', (
    tester,
  ) async {
    await open(tester, details: false);
    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getTopLeft(find.text('From')).dy, greaterThan(screen));
    expect(find.bySemanticsLabel('Set alarms'), findsOneWidget);

    await tester.showDetails();
    expect(tester.getTopLeft(find.text('From')).dy, lessThan(screen * 0.75));
    // The mascot is still there, smaller, and still the switch.
    await tester.tap(find.bySemanticsLabel('Set alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(scheduler.pending, hasLength(7));
  });

  testWidgets('a drag that starts on the mascot scrolls to the details', (
    tester,
  ) async {
    await open(tester, details: false);
    await tester.fling(
      find.bySemanticsLabel('Set alarms'),
      const Offset(0, -200),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getTopLeft(find.text('From')).dy, lessThan(screen * 0.75));
    expect(scheduler.scheduleCalls, 0);
  });

  testWidgets('picking an interval changes the alarms', (tester) async {
    final controller = await open(tester);
    await tester.tap(find.text('30'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.plan.intervalMinutes, 30);
    expect(find.textContaining('4 alarms'), findsOneWidget);
    expect(find.text('An alarm every 30 minutes'), findsOneWidget);
  });

  testWidgets('picking a time in the sheet changes the window', (tester) async {
    final controller = await open(tester);
    await tester.tap(find.text('From'));
    await tester.pumpAndSettleSheet();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);

    // Two hours later on the hour wheel.
    await tester.drag(
      find.byType(CupertinoPicker).first,
      const Offset(0, -64),
      warnIfMissed: false,
    );
    await tester.pumpAndSettleSheet();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettleSheet();

    expect(find.byType(CupertinoDatePicker), findsNothing);
    expect(controller.plan.startMinutes, isNot(9 * 60));
    expect(controller.plan.endMinutes, 10 * 60 + 30);
  });

  testWidgets('closing the sheet without Done changes nothing', (tester) async {
    final controller = await open(tester);
    await tester.tap(find.text('Until'));
    await tester.pumpAndSettleSheet();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettleSheet();
    expect(find.byType(CupertinoDatePicker), findsNothing);
    expect(controller.plan, AlarmPlan.initial);
  });

  testWidgets('an end before the start is marked as the next day', (
    tester,
  ) async {
    await open(
      tester,
      plan: const AlarmPlan(
        startMinutes: 23 * 60 + 30,
        endMinutes: 30,
        intervalMinutes: 30,
        extraAtEnd: false,
      ),
    );
    expect(find.text('· next day'), findsOneWidget);
    expect(find.textContaining('3 alarms'), findsOneWidget);
  });

  testWidgets('too many alarms: says so and cannot be set', (tester) async {
    await open(
      tester,
      plan: const AlarmPlan(
        startMinutes: 0,
        endMinutes: 12 * 60,
        intervalMinutes: 5,
        extraAtEnd: false,
      ),
    );
    expect(find.textContaining('145 alarms'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Set alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(scheduler.scheduleCalls, 0);
    expect(find.bySemanticsLabel('Set alarms'), findsOneWidget);
  });

  testWidgets('without permission: explains and opens Settings', (
    tester,
  ) async {
    await open(tester);
    scheduler.allowed = false;
    await tester.tap(find.bySemanticsLabel('Set alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining("isn't allowed"), findsOneWidget);
    expect(find.bySemanticsLabel('Set alarms'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    await tester.pump();
    expect(scheduler.settingsOpened, 1);
  });

  testWidgets('refused at the start: explains right away', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final denied = FakeScheduler()..allowed = false;
    final controller = AlarmController(scheduler: denied, store: AlarmStore());
    await tester.runAsync(controller.load);
    await tester.pumpWidget(
      NimboApp(controller: controller, sky: SkyController()),
    );
    await tester.pump();
    expect(denied.permissionRequests, 1);
    expect(find.textContaining("isn't allowed"), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);

    // Back from Settings with the permission given.
    denied.allowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining("isn't allowed"), findsNothing);
  });

  group('one alarm or several', () {
    testWidgets('the tab for one alarm leaves a single time field', (
      tester,
    ) async {
      final controller = await open(tester);
      expect(find.text('From'), findsOneWidget);
      expect(find.text('Until'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('One alarm'));
      await tester.pumpAndSettleSheet();

      expect(controller.plan.single, isTrue);
      expect(find.text('At'), findsOneWidget);
      expect(find.text('From'), findsNothing);
      expect(find.text('Until'), findsNothing);
      expect(find.byType(CupertinoSwitch), findsNothing);
      expect(find.textContaining('1 alarm ·'), findsOneWidget);
      expect(find.bySemanticsLabel('Set alarm'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Set alarm'));
      await tester.pump(const Duration(seconds: 1));
      expect(scheduler.pending, [DateTime(2026, 12, 19, 9)]);
      expect(find.textContaining('Your alarm is set for'), findsOneWidget);
      expect(find.bySemanticsLabel('Turn off alarm'), findsOneWidget);
    });

    testWidgets('the tab for several brings both fields back', (tester) async {
      final controller = await open(
        tester,
        plan: AlarmPlan.initial.copyWith(single: true),
      );
      expect(find.text('At'), findsOneWidget);
      expect(find.text('Until'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Several alarms'));
      await tester.pumpAndSettleSheet();

      expect(controller.plan.single, isFalse);
      expect(find.text('From'), findsOneWidget);
      expect(find.text('Until'), findsOneWidget);
      expect(find.textContaining('7 alarms'), findsOneWidget);
      expect(find.byType(CupertinoSwitch), findsOneWidget);
    });

    testWidgets('sliding right goes to one alarm, left back to several', (
      tester,
    ) async {
      final controller = await open(tester);
      await tester.fling(find.text('From'), const Offset(260, 0), 900);
      await tester.pumpAndSettleSheet();
      expect(controller.plan.single, isTrue);
      expect(find.text('Until'), findsNothing);

      await tester.fling(find.text('At'), const Offset(-260, 0), 900);
      await tester.pumpAndSettleSheet();
      expect(controller.plan.single, isFalse);
      expect(find.text('Until'), findsOneWidget);
    });

    testWidgets('a short, slow slide springs back', (tester) async {
      final controller = await open(tester);
      await tester.timedDrag(
        find.text('From'),
        const Offset(40, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettleSheet();
      expect(controller.plan.single, isFalse);
      expect(find.text('Until'), findsOneWidget);
    });

    testWidgets('halfway through a slide both fields are on screen', (
      tester,
    ) async {
      await open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('From')),
      );
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(120, 0));
      await tester.pump();
      expect(find.text('Until'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await gesture.up();
      await tester.pumpAndSettleSheet();
    });

    testWidgets('tapping the selected tab changes nothing', (tester) async {
      final controller = await open(tester);
      await tester.tap(find.bySemanticsLabel('Several alarms'));
      await tester.pumpAndSettleSheet();
      expect(controller.plan, AlarmPlan.initial);
    });

    testWidgets('the time of one alarm can be picked', (tester) async {
      final controller = await open(
        tester,
        plan: AlarmPlan.initial.copyWith(single: true),
      );
      await tester.tap(find.text('At'));
      await tester.pumpAndSettleSheet();
      await tester.drag(
        find.byType(CupertinoPicker).first,
        const Offset(0, -64),
        warnIfMissed: false,
      );
      await tester.pumpAndSettleSheet();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettleSheet();
      expect(controller.plan.startMinutes, isNot(9 * 60));
      expect(controller.plan.single, isTrue);
    });

    testWidgets('one alarm fits a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(
        tester,
        locale: const Locale('es'),
        plan: AlarmPlan.initial.copyWith(single: true),
      );
      expect(find.text('A las'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a failure: says so and stays off', (tester) async {
    await open(tester);
    scheduler.fail = true;
    await tester.tap(find.bySemanticsLabel('Set alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining("couldn't be set"), findsOneWidget);
    expect(find.bySemanticsLabel('Set alarms'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, locale: const Locale('es'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('set the alarms, add the extra one, turn them off', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('When do you want to wake up?'), findsOneWidget);
    expect(find.text('9:00 AM'), findsNWidgets(2)); // The tile and the chip.
    expect(find.textContaining('7 alarms'), findsOneWidget);

    await tester.ensureVisible(find.byType(CupertinoSwitch));
    await tester.pump();
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('8 alarms'), findsOneWidget);
    expect(find.text('10:22 AM'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Set alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(scheduler.pending, hasLength(8));
    expect(find.text('Sleep well'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Turn off alarms'));
    await tester.pump(const Duration(seconds: 1));
    expect(scheduler.pending, isEmpty);
    expect(find.bySemanticsLabel('Set alarms'), findsOneWidget);
  });
}

extension on WidgetTester {
  /// Scrolls from the mascot alone down to the alarm details.
  Future<void> showDetails() async {
    await tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await pump();
    await pump(const Duration(seconds: 1));
  }

  /// The clouds never stop drifting, so pumpAndSettle would never return.
  Future<void> pumpAndSettleSheet() async {
    for (var i = 0; i < 12; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }
}
