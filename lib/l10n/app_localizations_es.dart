// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Nimbo';

  @override
  String get headlineOff => '¿Cuándo quieres despertarte?';

  @override
  String get headlineOn => 'Dulces sueños';

  @override
  String get sublineOff => 'Elige un intervalo y reparto las alarmas en él.';

  @override
  String sublineOn(String time) {
    return 'Tus alarmas están puestas. La próxima suena a las $time.';
  }

  @override
  String get from => 'Desde';

  @override
  String get until => 'Hasta';

  @override
  String get nextDay => 'día siguiente';

  @override
  String everyTitle(int minutes) {
    return 'Una alarma cada $minutes minutos';
  }

  @override
  String get minutesShort => 'min';

  @override
  String get extraTitle => 'Más alarmas al final';

  @override
  String get extraSubtitle => 'Añade una a mitad del último tramo';

  @override
  String alarmCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alarmas',
      one: '1 alarma',
    );
    return '$_temp0';
  }

  @override
  String get today => 'hoy';

  @override
  String get tomorrow => 'mañana';

  @override
  String extraAlarmLabel(String time) {
    return '$time, alarma extra';
  }

  @override
  String get setAlarms => 'Poner alarmas';

  @override
  String get turnOff => 'Apagar alarmas';

  @override
  String get done => 'Listo';

  @override
  String get permissionDenied =>
      'Nimbo no tiene permiso para poner alarmas. Actívalo en Ajustes.';

  @override
  String get openSettings => 'Abrir Ajustes';

  @override
  String tooMany(int count, int max) {
    return 'Serían $count alarmas. Elige un intervalo más corto o más tiempo entre alarmas, hasta $max.';
  }

  @override
  String get failed =>
      'No se han podido poner las alarmas. Inténtalo de nuevo.';

  @override
  String get alarmTitle => 'Hora de despertarse';

  @override
  String get alarmStop => 'Parar';

  @override
  String get alarmAwake => 'Ya desperté';

  @override
  String get tabSingle => 'Una alarma';

  @override
  String get tabMultiple => 'Varias alarmas';

  @override
  String get at => 'A las';

  @override
  String get sublineOffSingle => 'Elige una hora y te despierto entonces.';

  @override
  String sublineOnSingle(String time) {
    return 'Tu alarma está puesta para las $time.';
  }

  @override
  String get setAlarm => 'Poner alarma';

  @override
  String get turnOffSingle => 'Apagar alarma';

  @override
  String get switchToDay => 'Cambiar al cielo de día';

  @override
  String get switchToNight => 'Cambiar al cielo de noche';
}
