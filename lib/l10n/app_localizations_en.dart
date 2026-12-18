// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Nimbo';

  @override
  String get headlineOff => 'When do you want to wake up?';

  @override
  String get headlineOn => 'Sleep well';

  @override
  String get sublineOff =>
      'Pick a window and I\'ll spread the alarms across it.';

  @override
  String sublineOn(String time) {
    return 'Your alarms are set. The next one rings at $time.';
  }

  @override
  String get from => 'From';

  @override
  String get until => 'Until';

  @override
  String get nextDay => 'next day';

  @override
  String everyTitle(int minutes) {
    return 'An alarm every $minutes minutes';
  }

  @override
  String get minutesShort => 'min';

  @override
  String get extraTitle => 'More alarms at the end';

  @override
  String get extraSubtitle => 'Adds one halfway through the last gap';

  @override
  String alarmCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alarms',
      one: '1 alarm',
    );
    return '$_temp0';
  }

  @override
  String get today => 'today';

  @override
  String get tomorrow => 'tomorrow';

  @override
  String extraAlarmLabel(String time) {
    return '$time, extra alarm';
  }

  @override
  String get setAlarms => 'Set alarms';

  @override
  String get turnOff => 'Turn off alarms';

  @override
  String get done => 'Done';

  @override
  String get permissionDenied =>
      'Nimbo isn\'t allowed to set alarms. Allow it in Settings.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String tooMany(int count, int max) {
    return 'That would be $count alarms. Pick a shorter window or a longer gap, up to $max.';
  }

  @override
  String get failed => 'The alarms couldn\'t be set. Try again.';

  @override
  String get alarmTitle => 'Time to wake up';

  @override
  String get alarmStop => 'Stop';

  @override
  String get alarmAwake => 'I\'m awake';

  @override
  String get tabSingle => 'One alarm';

  @override
  String get tabMultiple => 'Several alarms';

  @override
  String get at => 'At';

  @override
  String get sublineOffSingle => 'Pick a time and I\'ll wake you then.';

  @override
  String sublineOnSingle(String time) {
    return 'Your alarm is set for $time.';
  }

  @override
  String get setAlarm => 'Set alarm';

  @override
  String get turnOffSingle => 'Turn off alarm';

  @override
  String get switchToDay => 'Switch to the day sky';

  @override
  String get switchToNight => 'Switch to the night sky';
}
