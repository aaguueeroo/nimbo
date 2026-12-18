import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_test/flutter_test.dart';
import 'package:nimbo/alarm_controller.dart';
import 'package:nimbo/data/alarm_store.dart';
import 'package:nimbo/debug/debug_scheduler.dart';
import 'package:nimbo/debug/debug_tools.dart';
import 'package:nimbo/debug/mascot_lab.dart';
import 'package:nimbo/debug/secret_tap.dart';
import 'package:nimbo/domain/sky.dart';
import 'package:nimbo/main.dart';
import 'package:nimbo/platform/alarm_scheduler.dart';
import 'package:nimbo/sky_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm_controller_test.dart' show FakeScheduler;

void main() {
  final night = DateTime(2026, 12, 18, 23);

  group('the debug screen', () {
    late DebugTools tools;
    late FakeScheduler system;

    Future<AlarmController> open(
      WidgetTester tester, {
      bool withTools = true,
    }) async {
      SharedPreferences.setMockInitialValues({});
      system = FakeScheduler();
      tools = DebugTools();
      final controller = AlarmController(
        scheduler: withTools ? tools.wrapScheduler(system) : system,
        store: AlarmStore(),
        clock: () => night,
      );
      await tester.runAsync(controller.load);
      await tester.pumpWidget(
        NimboApp(
          controller: controller,
          sky: SkyController(clock: () => night),
          debug: withTools ? tools : null,
        ),
      );
      await tester.pump();
      return controller;
    }

    Future<void> tapName(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(find.text('nimbo'));
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.settle();
    }

    testWidgets('opens with five quick taps on the name', (tester) async {
      await open(tester);
      expect(debugToolsEnabled, isTrue, reason: 'tests run in debug mode');
      await tapName(tester, 5);
      expect(find.text('Debug'), findsOneWidget);
      expect(find.text('Mascot'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.settle();
      expect(find.text('Debug'), findsNothing);
    });

    testWidgets('four taps, or taps too far apart, do not open it', (
      tester,
    ) async {
      await open(tester);
      await tapName(tester, 4);
      expect(find.text('Debug'), findsNothing);
      await tapName(tester, 1);
      expect(find.text('Debug'), findsNothing);
    });

    testWidgets('without the tools there is no way in', (tester) async {
      await open(tester, withTools: false);
      expect(find.byType(SecretTap), findsNothing);
      await tapName(tester, 5);
      expect(find.text('Debug'), findsNothing);
    });

    testWidgets('the mascot lab: the switch turns it on, taps go through '
        'the states', (tester) async {
      await open(tester);
      await tapName(tester, 5);
      expect(find.text('Off'), findsOneWidget);

      await tester.tap(find.text('Alarm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Calm · 1 of 5'), findsOneWidget);
      expect(find.bySemanticsLabel('Turn off alarms'), findsOneWidget);

      for (final pose in onPoses.skip(1)) {
        await tester.tap(find.bySemanticsLabel('Turn off alarms'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('${pose.name} · ${onPoses.indexOf(pose) + 1} of 5'),
          findsOneWidget,
        );
      }
      // Round again.
      await tester.tap(find.bySemanticsLabel('Turn off alarms'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Calm · 1 of 5'), findsOneWidget);

      await tester.tap(find.text('Alarm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Off'), findsOneWidget);
      // The lab never touches the real alarms.
      expect(system.scheduleCalls, 0);
    });

    testWidgets('every tab fits a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      await tapName(tester, 5);
      for (final tab in ['States', 'Looks', 'Data', 'Mascot']) {
        await tester.tap(find.text(tab));
        await tester.settle();
        expect(tester.takeException(), isNull, reason: tab);
      }
    });

    testWidgets('a preset changes the plan, and it can be undone', (
      tester,
    ) async {
      final controller = await open(tester);
      final before = controller.plan;
      await tapName(tester, 5);
      await tester.tap(find.text('States'));
      await tester.settle();
      await tester.tap(find.text('Too many alarms'));
      await tester.pump();
      expect(controller.tooMany, isTrue);
      await tester.ensureVisible(find.text('Back to my plan'));
      await tester.tap(find.text('Back to my plan'));
      await tester.pump();
      expect(controller.plan, before);
    });

    testWidgets('looks: text size and slow motion reach the home screen', (
      tester,
    ) async {
      addTearDown(() => timeDilation = 1);
      await open(tester);
      tools.looks
        ..textScale = 1.6
        ..slowMotion = 5;
      await tester.pump();
      final context = tester.element(find.text('nimbo'));
      expect(MediaQuery.textScalerOf(context).scale(10), 16);
      expect(timeDilation, 5);
      expect(find.textContaining('DEBUG'), findsOneWidget);
      tools.looks.reset();
      await tester.pump();
      expect(timeDilation, 1);
      expect(find.textContaining('DEBUG'), findsNothing);
    });
  });

  group('DebugScheduler', () {
    late FakeScheduler system;
    late DebugScheduler debug;
    late AlarmController controller;
    late DateTime now;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      now = night;
      system = FakeScheduler();
      debug = DebugScheduler(system, clock: () => now);
      controller = AlarmController(
        scheduler: debug,
        store: AlarmStore(),
        clock: () => now,
      );
      await controller.load();
    });

    test('passes everything to the system by default', () async {
      await controller.turnOn();
      expect(controller.active, isTrue);
      expect(system.pending, hasLength(7));
      expect(
        debug.calls.map((call) => call.text),
        contains('schedule(7) → ok'),
      );
    });

    test('a denied permission shows as the app\'s problem', () async {
      debug.permission = false;
      await controller.checkPermission();
      expect(controller.issue, AlarmIssue.permissionDenied);
      await controller.turnOn();
      expect(controller.active, isFalse);
      expect(system.scheduleCalls, 0);
    });

    test('a failure to set the alarms', () async {
      debug.failSchedule = true;
      await controller.turnOn();
      expect(controller.issue, AlarmIssue.failed);
      expect(controller.active, isFalse);
    });

    test('ringing, whatever the system says', () async {
      debug.ringing = true;
      await controller.refresh();
      expect(controller.ringing, isTrue);
    });

    test('a slow system keeps the app busy meanwhile', () async {
      debug.delay = const Duration(milliseconds: 50);
      final turningOn = controller.turnOn();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(controller.busy, isTrue);
      await turningOn;
      expect(controller.busy, isFalse);
      expect(controller.active, isTrue);
    });

    test('fake alarms stay in memory and ring for a while', () async {
      debug.fakeAlarms = true;
      await debug.schedule([now.add(const Duration(minutes: 1))], _texts);
      expect(system.scheduleCalls, 0);
      expect(await debug.pendingCount(), 1);
      expect(await debug.isRinging(), isFalse);

      now = now.add(const Duration(minutes: 1, seconds: 5));
      expect(await debug.pendingCount(), 0);
      expect(await debug.isRinging(), isTrue);

      now = now.add(DebugScheduler.fakeRing);
      expect(await debug.isRinging(), isFalse);

      await debug.schedule([now.add(const Duration(minutes: 1))], _texts);
      await debug.cancelAll();
      expect(await debug.pendingCount(), 0);
    });
  });

  test('the sky shows the debug time until the sun or moon is tapped', () {
    final sky = SkyController(clock: () => night);
    expect(sky.look, SkyLook.fullNight);
    setDebugSky(sky, 13 * 60);
    expect(sky.look, SkyLook.day);
    expect(debugSkyMinutes(sky), 13 * 60);
    sky.toggle();
    expect(sky.debugTime, isNull);
    expect(sky.look, SkyLook.fullNight);
  });
}

extension on WidgetTester {
  /// The clouds never stop drifting, so pumpAndSettle would never return.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }
}

const _texts = AlarmTexts(title: 'Wake', stop: 'Stop', awake: 'Awake');
