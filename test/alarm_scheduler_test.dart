import 'package:nimbo/platform/alarm_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nimbo/alarms');
  const texts = AlarmTexts(title: 'Wake', stop: 'Stop', awake: 'Awake');
  final calls = <MethodCall>[];
  Object? Function(MethodCall call)? answer;

  setUp(() {
    calls.clear();
    answer = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return answer?.call(call);
        });
  });

  test('schedule sends each time and the words to the system', () async {
    final times = [DateTime(2026, 12, 19, 9), DateTime(2026, 12, 19, 9, 15)];
    await AlarmKitScheduler().schedule(times, texts);

    expect(calls.single.method, 'schedule');
    final arguments = calls.single.arguments as Map;
    expect(arguments['times'], [
      for (final time in times) time.millisecondsSinceEpoch,
    ]);
    expect(arguments['title'], 'Wake');
    expect(arguments['stop'], 'Stop');
    expect(arguments['awake'], 'Awake');
  });

  test('the system limit comes back as AlarmLimitException', () async {
    answer = (_) => throw PlatformException(code: 'limit');
    expect(
      AlarmKitScheduler().schedule([DateTime(2026, 12, 19, 9)], texts),
      throwsA(isA<AlarmLimitException>()),
    );
  });

  test('other system errors are passed on', () async {
    answer = (_) => throw PlatformException(code: 'failed');
    expect(
      AlarmKitScheduler().schedule([DateTime(2026, 12, 19, 9)], texts),
      throwsA(isA<PlatformException>()),
    );
  });

  test('permission and pending count read the answers', () async {
    answer = (call) => call.method == 'requestPermission' ? true : 5;
    expect(await AlarmKitScheduler().requestPermission(), isTrue);
    expect(await AlarmKitScheduler().pendingCount(), 5);
  });

  test('no answer means no permission and no alarms', () async {
    expect(await AlarmKitScheduler().requestPermission(), isFalse);
    expect(await AlarmKitScheduler().pendingCount(), 0);
  });

  test('cancel and settings reach the system', () async {
    await AlarmKitScheduler().cancelAll();
    await AlarmKitScheduler().openSettings();
    expect(calls.map((c) => c.method), ['cancelAll', 'openSettings']);
  });

  test('two requests for permission at once ask the system once', () async {
    answer = (_) => true;
    final scheduler = AlarmKitScheduler();
    final both = await Future.wait([
      scheduler.requestPermission(),
      scheduler.requestPermission(),
    ]);
    expect(both, [true, true]);
    expect(calls, hasLength(1));

    // A later request asks again.
    await scheduler.requestPermission();
    expect(calls, hasLength(2));
  });
}
