import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' show RiveNative;

import 'alarm_controller.dart';
import 'data/alarm_store.dart';
import 'debug/debug_tools.dart';
import 'l10n/app_localizations.dart';
import 'platform/alarm_scheduler.dart';
import 'sky_controller.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Draws the mascot. Without it the app still works, with a still one.
    await RiveNative.init();
  } on Object {
    // Nothing to do: Mascot falls back by itself.
  }
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Only in builds with the debug tools; a release build has none of it.
  final debug = debugToolsEnabled ? DebugTools() : null;
  final AlarmScheduler scheduler = AlarmKitScheduler();
  final controller = AlarmController(
    scheduler: debug?.wrapScheduler(scheduler) ?? scheduler,
    store: AlarmStore(),
  )..load();
  final sky = SkyController()..load();
  runApp(NimboApp(controller: controller, sky: sky, debug: debug));
}

class NimboApp extends StatelessWidget {
  const NimboApp({
    super.key,
    required this.controller,
    required this.sky,
    this.debug,
  });

  final AlarmController controller;
  final SkyController sky;

  /// In builds with [debugToolsEnabled] only.
  final DebugTools? debug;

  @override
  Widget build(BuildContext context) {
    final debug = this.debug;
    if (!debugToolsEnabled || debug == null) return _app(null);
    return ListenableBuilder(
      listenable: debug.looks,
      builder: (context, _) => _app(debug),
    );
  }

  Widget _app(DebugTools? debug) {
    final looks = debug?.looks;
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: looks?.locale,
      showPerformanceOverlay: looks?.performance ?? false,
      showSemanticsDebugger: looks?.semantics ?? false,
      builder: looks?.wrap,
      home: HomeScreen(controller: controller, sky: sky, debug: debug),
    );
  }
}
