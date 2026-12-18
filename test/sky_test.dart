import 'package:flutter_test/flutter_test.dart';
import 'package:nimbo/domain/sky.dart';
import 'package:nimbo/sky_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime at(int hour, [int minute = 0]) => DateTime(2026, 12, 18, hour, minute);

void main() {
  group('the sky by the clock', () {
    test('full night and full day away from sunrise and sunset', () {
      expect(skyAt(at(3)), SkyLook.fullNight);
      expect(skyAt(at(23)), SkyLook.fullNight);
      expect(skyAt(at(12)), SkyLook.day);
    });

    test('a sunrise glows in its middle, between night and day', () {
      final look = skyAt(at(7, 15));
      expect(look.night, closeTo(0.5, 0.001));
      expect(look.glow, closeTo(1, 0.001));
      expect(look.dusk, isFalse);
    });

    test('a sunset glows in its middle, between day and night', () {
      final look = skyAt(at(19, 45));
      expect(look.night, closeTo(0.5, 0.001));
      expect(look.glow, closeTo(1, 0.001));
      expect(look.dusk, isTrue);
    });

    test('it moves slowly: no jump from one minute to the next', () {
      var before = skyAt(at(0));
      for (var minute = 1; minute < 24 * 60; minute++) {
        final look = skyAt(at(minute ~/ 60, minute % 60));
        expect((look.night - before.night).abs(), lessThan(0.02));
        expect((look.glow - before.glow).abs(), lessThan(0.04));
        before = look;
      }
    });

    test('the sunset darkens as it goes', () {
      expect(skyAt(at(19, 10)).night, lessThan(skyAt(at(19, 40)).night));
      expect(skyAt(at(19, 40)).night, lessThan(skyAt(at(20, 20)).night));
    });
  });

  group('the sky by hand', () {
    late DateTime now;
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('follows the clock until asked otherwise', () {
      now = at(12);
      final sky = SkyController(clock: () => now);
      expect(sky.dark, isFalse);
      now = at(23);
      sky.refresh();
      expect(sky.dark, isTrue);
    });

    test('a switch at noon gives the night, and another the day back', () {
      now = at(12);
      final sky = SkyController(clock: () => now);
      sky.toggle();
      expect(sky.look, SkyLook.fullNight);
      sky.toggle();
      expect(sky.look, SkyLook.day);
    });

    test('the choice is kept until the clock agrees, then the clock leads', () {
      now = at(12);
      final sky = SkyController(clock: () => now);
      sky.toggle();
      now = at(17);
      sky.refresh();
      expect(sky.look, SkyLook.fullNight);
      now = at(23);
      sky.refresh();
      now = at(12).add(const Duration(days: 1));
      sky.refresh();
      expect(sky.look, SkyLook.day);
    });

    test('the choice comes back after closing the app', () async {
      now = at(12);
      SkyController(clock: () => now).toggle();
      await Future<void>.delayed(Duration.zero);
      final reopened = SkyController(clock: () => now);
      expect(reopened.dark, isFalse);
      await reopened.load();
      expect(reopened.look, SkyLook.fullNight);
    });
  });
}
