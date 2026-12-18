import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Nimbo'**
  String get appTitle;

  /// No description provided for @headlineOff.
  ///
  /// In en, this message translates to:
  /// **'When do you want to wake up?'**
  String get headlineOff;

  /// No description provided for @headlineOn.
  ///
  /// In en, this message translates to:
  /// **'Sleep well'**
  String get headlineOn;

  /// No description provided for @sublineOff.
  ///
  /// In en, this message translates to:
  /// **'Pick a window and I\'ll spread the alarms across it.'**
  String get sublineOff;

  /// No description provided for @sublineOn.
  ///
  /// In en, this message translates to:
  /// **'Your alarms are set. The next one rings at {time}.'**
  String sublineOn(String time);

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @until.
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get until;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'next day'**
  String get nextDay;

  /// No description provided for @everyTitle.
  ///
  /// In en, this message translates to:
  /// **'An alarm every {minutes} minutes'**
  String everyTitle(int minutes);

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get minutesShort;

  /// No description provided for @extraTitle.
  ///
  /// In en, this message translates to:
  /// **'More alarms at the end'**
  String get extraTitle;

  /// No description provided for @extraSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adds one halfway through the last gap'**
  String get extraSubtitle;

  /// No description provided for @alarmCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 alarm} other{{count} alarms}}'**
  String alarmCount(int count);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow'**
  String get tomorrow;

  /// No description provided for @extraAlarmLabel.
  ///
  /// In en, this message translates to:
  /// **'{time}, extra alarm'**
  String extraAlarmLabel(String time);

  /// No description provided for @setAlarms.
  ///
  /// In en, this message translates to:
  /// **'Set alarms'**
  String get setAlarms;

  /// No description provided for @turnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off alarms'**
  String get turnOff;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @permissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Nimbo isn\'t allowed to set alarms. Allow it in Settings.'**
  String get permissionDenied;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @tooMany.
  ///
  /// In en, this message translates to:
  /// **'That would be {count} alarms. Pick a shorter window or a longer gap, up to {max}.'**
  String tooMany(int count, int max);

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'The alarms couldn\'t be set. Try again.'**
  String get failed;

  /// No description provided for @alarmTitle.
  ///
  /// In en, this message translates to:
  /// **'Time to wake up'**
  String get alarmTitle;

  /// No description provided for @alarmStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get alarmStop;

  /// No description provided for @alarmAwake.
  ///
  /// In en, this message translates to:
  /// **'I\'m awake'**
  String get alarmAwake;

  /// No description provided for @tabSingle.
  ///
  /// In en, this message translates to:
  /// **'One alarm'**
  String get tabSingle;

  /// No description provided for @tabMultiple.
  ///
  /// In en, this message translates to:
  /// **'Several alarms'**
  String get tabMultiple;

  /// No description provided for @at.
  ///
  /// In en, this message translates to:
  /// **'At'**
  String get at;

  /// No description provided for @sublineOffSingle.
  ///
  /// In en, this message translates to:
  /// **'Pick a time and I\'ll wake you then.'**
  String get sublineOffSingle;

  /// No description provided for @sublineOnSingle.
  ///
  /// In en, this message translates to:
  /// **'Your alarm is set for {time}.'**
  String sublineOnSingle(String time);

  /// No description provided for @setAlarm.
  ///
  /// In en, this message translates to:
  /// **'Set alarm'**
  String get setAlarm;

  /// No description provided for @turnOffSingle.
  ///
  /// In en, this message translates to:
  /// **'Turn off alarm'**
  String get turnOffSingle;

  /// No description provided for @switchToDay.
  ///
  /// In en, this message translates to:
  /// **'Switch to the day sky'**
  String get switchToDay;

  /// No description provided for @switchToNight.
  ///
  /// In en, this message translates to:
  /// **'Switch to the night sky'**
  String get switchToNight;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
