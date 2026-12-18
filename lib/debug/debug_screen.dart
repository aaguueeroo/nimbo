import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' show RiveNative;
import 'package:shared_preferences/shared_preferences.dart';

import '../alarm_controller.dart';
import '../domain/alarm_plan.dart';
import '../domain/sky.dart';
import '../sky_controller.dart';
import '../ui/theme.dart';
import 'debug_scheduler.dart';
import 'debug_tools.dart';
import 'debug_widgets.dart';
import 'mascot_lab.dart';

/// The debug screen: the mascot and its states, the states of the app, how
/// the app looks, and what it knows right now. Only in builds with
/// [debugToolsEnabled], opened with five quick taps on "nimbo" at the top
/// of the home screen.
class DebugScreen extends StatelessWidget {
  const DebugScreen({
    super.key,
    required this.tools,
    required this.controller,
    required this.sky,
  });

  final DebugTools tools;
  final AlarmController controller;
  final SkyController sky;

  static Route<void> route({
    required DebugTools tools,
    required AlarmController controller,
    required SkyController sky,
  }) {
    return MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          DebugScreen(tools: tools, controller: controller, sky: sky),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final tabStyle = nunito(15, 800, Sky.ink);
    // A text size picked here is for the app: this screen keeps the
    // system's, to stay usable.
    return MediaQuery(
      data: media.copyWith(
        textScaler: tools.looks.systemMedia?.textScaler ?? media.textScaler,
      ),
      child: DefaultTabController(
        length: 4,
        child: Scaffold(
          backgroundColor: Sky.mist,
          appBar: AppBar(
            backgroundColor: Sky.mist,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded, color: Sky.ink),
              onPressed: () => Navigator.of(context).pop(),
            ),
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Debug', style: nunito(20, 900, Sky.ink)),
                Text(
                  kDebugMode
                      ? 'Debug build only: not in the store app'
                      : 'Profile build with the debug tools',
                  style: nunito(12, 700, Sky.inkSoft),
                ),
              ],
            ),
            bottom: TabBar(
              labelStyle: tabStyle,
              unselectedLabelStyle: tabStyle,
              labelColor: Sky.ink,
              unselectedLabelColor: Sky.inkSoft,
              indicatorColor: Sky.periwinkle,
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(text: 'Mascot'),
                Tab(text: 'States'),
                Tab(text: 'Looks'),
                Tab(text: 'Data'),
              ],
            ),
          ),
          body: TabBarView(
            // Tabs change by tapping them: the sliders inside need the
            // sideways drags.
            physics: const NeverScrollableScrollPhysics(),
            children: [
              MascotLab(tools: tools, controller: controller, sky: sky),
              _StatesTab(tools: tools, controller: controller, sky: sky),
              _LooksTab(tools: tools, sky: sky),
              _DataTab(tools: tools, controller: controller, sky: sky),
            ],
          ),
        ),
      ),
    );
  }
}

const _padding = EdgeInsets.fromLTRB(16, 12, 16, 32);

String _two(int value) => value.toString().padLeft(2, '0');

String _clock(int minutes) => '${minutes ~/ 60 % 24}:${_two(minutes % 60)}';

String _dateTime(DateTime time) =>
    '${time.year}-${_two(time.month)}-${_two(time.day)} '
    '${_two(time.hour)}:${_two(time.minute)}';

String _seconds(DateTime time) =>
    '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';

String _until(DateTime time, DateTime now) {
  final left = time.difference(now);
  if (left.isNegative) return 'now';
  final hours = left.inHours;
  final minutes = left.inMinutes % 60;
  final seconds = left.inSeconds % 60;
  return hours > 0
      ? '${hours}h ${_two(minutes)}m'
      : '${minutes}m ${_two(seconds)}s';
}

/// A plan, in one line.
String _describe(AlarmPlan plan) {
  final count = alarmSlots(plan).length;
  if (plan.single) return 'One at ${_clock(plan.startMinutes)}';
  return '${_clock(plan.startMinutes)} – ${_clock(plan.endMinutes)}, '
      'every ${plan.intervalMinutes} min'
      '${plan.extraAtEnd ? ', + extra' : ''} · $count alarms';
}

String _look(SkyLook look) =>
    'night ${look.night.toStringAsFixed(2)} · '
    'glow ${look.glow.toStringAsFixed(2)}'
    '${look.glow > 0 ? (look.dusk ? ' · sunset' : ' · sunrise') : ''}'
    '${look.dark ? ' · dark' : ''}';

/// Puts the app in each of its states, through the real code: the
/// scheduler fakes what the system answers, and the presets set plans.
class _StatesTab extends StatelessWidget {
  const _StatesTab({
    required this.tools,
    required this.controller,
    required this.sky,
  });

  final DebugTools tools;
  final AlarmController controller;
  final SkyController sky;

  static final _presets = <(String, AlarmPlan)>[
    ('As at first', AlarmPlan.initial),
    (
      'One alarm',
      AlarmPlan.initial.copyWith(single: true, startMinutes: 7 * 60 + 30),
    ),
    (
      'With the extra alarm',
      AlarmPlan.initial.copyWith(intervalMinutes: 20, extraAtEnd: true),
    ),
    (
      'Across midnight',
      const AlarmPlan(
        startMinutes: 23 * 60 + 30,
        endMinutes: 60,
        intervalMinutes: 10,
        extraAtEnd: false,
      ),
    ),
    (
      'The most alarms allowed',
      const AlarmPlan(
        startMinutes: 6 * 60,
        endMinutes: 10 * 60 + 55,
        intervalMinutes: 5,
        extraAtEnd: false,
      ),
    ),
    (
      'Too many alarms',
      const AlarmPlan(
        startMinutes: 0,
        endMinutes: 23 * 60 + 55,
        intervalMinutes: 5,
        extraAtEnd: false,
      ),
    ),
  ];

  void _usePlan(AlarmPlan plan) {
    HapticFeedback.selectionClick();
    tools.planBeforePresets ??= controller.plan;
    controller.updatePlan(plan);
  }

  /// One alarm at the next whole minute that is far enough away to set.
  Future<void> _ringSoon() async {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute + (now.second < 45 ? 1 : 2);
    _usePlan(
      controller.plan.copyWith(
        single: true,
        startMinutes: minutes % AlarmPlan.minutesPerDay,
      ),
    );
    if (!controller.active) await controller.turnOn();
  }

  /// A window that is under way, with its last third about to start, so
  /// the moods can be seen changing for real.
  Future<void> _windowUnderWay(int minutesGone) async {
    final now = DateTime.now();
    final start = now.hour * 60 + now.minute - minutesGone;
    _usePlan(
      AlarmPlan(
        startMinutes: start % AlarmPlan.minutesPerDay,
        endMinutes: (start + 30) % AlarmPlan.minutesPerDay,
        intervalMinutes: 5,
        extraAtEnd: false,
      ),
    );
    if (!controller.active) await controller.turnOn();
  }

  Future<void> _startFresh(BuildContext context) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start fresh?'),
        content: const Text(
          'Turns the alarms off and forgets the plan and the sky, like a '
          'new install. iOS keeps its answer about the permission.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start fresh'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await controller.turnOff();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    tools.planBeforePresets = null;
    await controller.load();
    await sky.load();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The app starts from the defaults.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final system = tools.scheduler;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?system]),
      builder: (context, _) => ListView(
        padding: _padding,
        children: [
          _now(),
          if (system != null) _system(system),
          _plans(),
          _alarms(),
          DebugCard(
            title: 'Start fresh',
            children: [
              DebugButton(
                label: 'Forget everything…',
                icon: Icons.restart_alt_rounded,
                tone: DebugTone.danger,
                onTap: () => _startFresh(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _now() {
    final issue = controller.issue;
    final states = <(String, bool)>[
      (controller.active ? 'On' : 'Off', true),
      ('Setting', controller.busy),
      ('Ringing', controller.ringing),
      ('Mood: ${controller.mood.name}', controller.active),
      ('No permission', issue == AlarmIssue.permissionDenied),
      ('Failed', issue == AlarmIssue.failed),
      ('Too many', controller.tooMany),
    ];
    return DebugCard(
      title: 'Right now',
      note: 'Close this screen to see the home screen in that state.',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (name, lit) in states)
              DebugPill(label: name, selected: lit, onTap: null),
          ],
        ),
      ],
    );
  }

  Widget _system(DebugScheduler system) {
    return DebugCard(
      title: 'The system',
      note:
          'Answers for AlarmKit, to reach states that are hard to get for '
          'real.',
      children: [
        DebugSwitch(
          label: 'Fake alarms',
          note:
              'Kept in memory, nothing is set on the device. Each one '
              '"rings" for ${DebugScheduler.fakeRing.inSeconds} s. Switching '
              'turns the alarms off.',
          value: system.fakeAlarms,
          onChanged: (fake) async {
            await controller.turnOff();
            system.fakeAlarms = fake;
            await controller.refresh();
          },
        ),
        DebugChoices<bool?>(
          label: 'Permission',
          options: const [
            (null, 'Ask iOS'),
            (true, 'Allowed'),
            (false, 'Denied'),
          ],
          value: system.permission,
          onChanged: (allowed) {
            system.permission = allowed;
            controller.checkPermission();
          },
        ),
        DebugSwitch(
          label: 'Setting alarms fails',
          value: system.failSchedule,
          onChanged: (fail) => system.failSchedule = fail,
        ),
        DebugSwitch(
          label: 'An alarm is ringing',
          value: system.ringing,
          onChanged: (ringing) {
            system.ringing = ringing;
            controller.refresh();
          },
        ),
        DebugChoices<Duration>(
          label: 'iOS takes',
          options: const [
            (Duration.zero, 'No time'),
            (Duration(seconds: 1), '1 second'),
            (Duration(seconds: 3), '3 seconds'),
          ],
          value: system.delay,
          onChanged: (delay) => system.delay = delay,
        ),
      ],
    );
  }

  Widget _plans() {
    final before = tools.planBeforePresets;
    return DebugCard(
      title: 'Plan',
      note: 'Replaces the plan in the app. Alarms that are on follow it.',
      children: [
        for (final (name, plan) in _presets)
          _PresetRow(
            name: name,
            about: _describe(plan),
            selected: controller.plan == plan,
            onTap: () => _usePlan(plan),
          ),
        if (before != null)
          DebugButton(
            label: 'Back to my plan',
            icon: Icons.undo_rounded,
            onTap: () {
              tools.planBeforePresets = null;
              controller.updatePlan(before);
            },
          ),
      ],
    );
  }

  Widget _alarms() {
    final active = controller.active;
    return DebugCard(
      title: 'Alarms',
      note: active
          ? 'The next one rings at '
                '${_dateTime(controller.alarms.firstOrNull?.time ?? DateTime.now())}.'
          : null,
      children: [
        DebugButton(
          label: active ? 'Turn the alarms off' : 'Set the alarms',
          icon: active ? Icons.alarm_off_rounded : Icons.alarm_on_rounded,
          tone: DebugTone.strong,
          onTap: controller.busy
              ? null
              : (active ? controller.turnOff : controller.turnOn),
        ),
        DebugButton(
          label: 'Ring in about a minute',
          icon: Icons.notifications_active_rounded,
          onTap: controller.busy ? null : _ringSoon,
        ),
        DebugButton(
          label: 'A window under way: happy, then sad, then mad',
          icon: Icons.mood_rounded,
          onTap: controller.busy ? null : () => _windowUnderWay(9),
        ),
        Text(
          'The window lasts 30 minutes and started 9 minutes ago: the mood '
          'turns sad in a minute and mad ten after. With fake alarms nothing '
          'sounds; the app shows them ringing for a while.',
          style: nunito(13, 600, Sky.inkSoft, height: 1.3),
        ),
      ],
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.name,
    required this.about,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String about;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: nunito(15, 800, Sky.ink)),
                    Text(about, style: mono(12, Sky.inkSoft)),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? Sky.periwinkle : Sky.mist,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How the app looks: its sky, text, language, clock and motion, and
/// Flutter's own overlays.
class _LooksTab extends StatelessWidget {
  const _LooksTab({required this.tools, required this.sky});

  final DebugTools tools;
  final SkyController sky;

  @override
  Widget build(BuildContext context) {
    final looks = tools.looks;
    return ListenableBuilder(
      listenable: Listenable.merge([looks, sky]),
      builder: (context, _) {
        final minutes = debugSkyMinutes(sky);
        final now = DateTime.now();
        final shown = minutes ?? now.hour * 60 + now.minute;
        return ListView(
          padding: _padding,
          children: [
            DebugCard(
              title: 'Sky',
              note: 'For the whole app, until you tap the sun or the moon.',
              children: [
                DebugSwitch(
                  label: 'Follow the clock',
                  value: minutes == null,
                  onChanged: (follow) =>
                      setDebugSky(sky, follow ? null : shown),
                ),
                DebugChoices<int?>(
                  options: skyPresets,
                  value: minutes,
                  onChanged: (minutes) => setDebugSky(sky, minutes),
                ),
                Slider(
                  value: shown.toDouble(),
                  max: AlarmPlan.minutesPerDay - 5,
                  divisions: AlarmPlan.minutesPerDay ~/ 5 - 1,
                  label: _clock(shown),
                  onChanged: (value) => setDebugSky(sky, value.round()),
                ),
                DebugRow(_clock(shown), _look(sky.look)),
              ],
            ),
            DebugCard(
              title: 'Text',
              children: [
                DebugChoices<double?>(
                  label: 'Size',
                  options: const [
                    (null, 'System'),
                    (0.85, '0.85×'),
                    (1, '1×'),
                    (1.3, '1.3×'),
                    (1.6, '1.6×'),
                    (2, '2×'),
                  ],
                  value: looks.textScale,
                  onChanged: (scale) => looks.textScale = scale,
                ),
                DebugChoices<Locale?>(
                  label: 'Language',
                  options: const [
                    (null, 'System'),
                    (Locale('en'), 'English'),
                    (Locale('es'), 'Español'),
                  ],
                  value: looks.locale,
                  onChanged: (locale) => looks.locale = locale,
                ),
                DebugChoices<bool?>(
                  label: 'Clock',
                  options: const [
                    (null, 'System'),
                    (false, '12-hour'),
                    (true, '24-hour'),
                  ],
                  value: looks.use24HourClock,
                  onChanged: (use24) => looks.use24HourClock = use24,
                ),
              ],
            ),
            DebugCard(
              title: 'Motion',
              children: [
                DebugChoices<double>(
                  label: 'Slow motion',
                  options: const [
                    (1, 'Off'),
                    (2, '2×'),
                    (5, '5×'),
                    (10, '10×'),
                  ],
                  value: looks.slowMotion,
                  onChanged: (value) => looks.slowMotion = value,
                ),
                DebugChoices<bool?>(
                  label: 'Reduce motion',
                  options: const [
                    (null, 'System'),
                    (true, 'On'),
                    (false, 'Off'),
                  ],
                  value: looks.reduceMotion,
                  onChanged: (reduce) => looks.reduceMotion = reduce,
                ),
              ],
            ),
            DebugCard(
              title: 'Overlays',
              children: [
                if (kDebugMode) ...[
                  DebugSwitch(
                    label: 'Layout bounds',
                    note: 'Outlines every box, padding and alignment.',
                    value: looks.layoutBounds,
                    onChanged: (on) => looks.layoutBounds = on,
                  ),
                  DebugSwitch(
                    label: 'Repaints',
                    note: 'A new color each time something paints again.',
                    value: looks.repaints,
                    onChanged: (on) => looks.repaints = on,
                  ),
                ],
                DebugSwitch(
                  label: 'Performance',
                  note: kDebugMode
                      ? 'Frame times. Debug builds are slow: judge in a '
                            'profile build.'
                      : 'Frame times.',
                  value: looks.performance,
                  onChanged: (on) => looks.performance = on,
                ),
                DebugSwitch(
                  label: 'What a screen reader reads',
                  note: 'Taps go through the labels while it is on.',
                  value: looks.semantics,
                  onChanged: (on) => looks.semantics = on,
                ),
              ],
            ),
            DebugButton(
              label: 'Back to how the system looks',
              icon: Icons.undo_rounded,
              onTap: () {
                looks.reset();
                setDebugSky(sky, null);
              },
            ),
          ],
        );
      },
    );
  }
}

/// What the app knows right now, refreshed every second.
class _DataTab extends StatefulWidget {
  const _DataTab({
    required this.tools,
    required this.controller,
    required this.sky,
  });

  final DebugTools tools;
  final AlarmController controller;
  final SkyController sky;

  @override
  State<_DataTab> createState() => _DataTabState();
}

typedef _Section = (String, List<(String, String)>);

class _DataTabState extends State<_DataTab> {
  Timer? _timer;
  int? _pending;
  bool? _systemRinging;
  Map<String, Object?> _saved = const {};

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final system = widget.tools.scheduler;
    int? pending;
    bool? ringing;
    var saved = const <String, Object?>{};
    if (system != null) {
      try {
        pending = await system.pendingCount();
        ringing = await system.isRinging();
      } on Object {
        // Shown as unknown.
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = {
        for (final key in prefs.getKeys().toList()..sort()) key: prefs.get(key),
      };
    } on Object {
      // Shown as empty.
    }
    if (!mounted) return;
    setState(() {
      _pending = pending;
      _systemRinging = ringing;
      _saved = saved;
    });
  }

  List<_Section> _sections(BuildContext context) {
    final controller = widget.controller;
    final plan = controller.plan;
    final alarms = controller.alarms;
    final now = DateTime.now();
    final system = widget.tools.scheduler;
    final looks = widget.tools.looks;
    final sky = widget.sky;
    final media = looks.systemMedia ?? MediaQuery.of(context);
    final view = View.of(context);
    String yes(bool value) => value ? 'yes' : 'no';
    return [
      (
        'Alarms',
        [
          ('Loaded', yes(controller.loaded)),
          ('On', yes(controller.active)),
          ('Setting', yes(controller.busy)),
          ('Ringing', yes(controller.ringing)),
          ('Mood', controller.mood.name),
          ('Problem', controller.issue?.name ?? 'none'),
          (
            'Too many',
            '${yes(controller.tooMany)} '
                '(${alarmSlots(plan).length} of ${AlarmController.maxAlarms})',
          ),
          ('Plan', _describe(plan)),
          ('Window', '${plan.windowMinutes} min'),
          (
            'Next',
            alarms.isEmpty
                ? '—'
                : '${_dateTime(alarms.first.time)}, '
                      'in ${_until(alarms.first.time, now)}',
          ),
          (
            controller.active ? 'Set' : 'Would set',
            alarms.isEmpty
                ? '—'
                : [
                    for (final alarm in alarms)
                      '${_two(alarm.time.hour)}:${_two(alarm.time.minute)}'
                          '${alarm.isExtra ? '+' : ''}',
                  ].join(' '),
          ),
        ],
      ),
      (
        'System',
        [
          (
            'Alarms go to',
            system == null
                ? 'AlarmKit'
                : (system.fakeAlarms ? 'memory (fake)' : 'AlarmKit'),
          ),
          ('Holds', _pending == null ? '?' : '$_pending'),
          ('Ringing', _systemRinging == null ? '?' : yes(_systemRinging!)),
          if (system != null) ...[
            (
              'Permission',
              switch (system.permission) {
                null => 'asks iOS',
                true => 'allowed (fake)',
                false => 'denied (fake)',
              },
            ),
            ('Setting fails', yes(system.failSchedule)),
            ('iOS takes', '${system.delay.inMilliseconds} ms'),
          ],
        ],
      ),
      if (system != null && system.calls.isNotEmpty)
        (
          'Calls to the system',
          [
            for (final call in system.calls.reversed.take(15))
              (_seconds(call.time), call.text),
          ],
        ),
      (
        'Sky',
        [
          ('Shows', _look(sky.look)),
          (
            'Because of',
            switch (sky.debugTime) {
              final time? =>
                'the debug screen (${_clock(time.hour * 60 + time.minute)})',
              null => 'the clock, or a tap on the sun or moon',
            },
          ),
          ('The clock says', _look(skyAt(now))),
        ],
      ),
      (
        'Device',
        [
          (
            'Screen',
            '${media.size.width.round()} × ${media.size.height.round()} pt, '
                '@${view.devicePixelRatio}x',
          ),
          (
            'Safe area',
            'top ${media.padding.top.round()}, '
                'bottom ${media.padding.bottom.round()}',
          ),
          ('Text size', '×${media.textScaler.scale(1).toStringAsFixed(2)}'),
          ('Bold text', yes(media.boldText)),
          ('Reduce motion', yes(media.disableAnimations)),
          ('24-hour clock', yes(media.alwaysUse24HourFormat)),
          ('Dark mode', yes(media.platformBrightness == Brightness.dark)),
          (
            'Languages',
            PlatformDispatcher.instance.locales
                .map((locale) => locale.toLanguageTag())
                .join(', '),
          ),
          ('App language', Localizations.localeOf(context).toLanguageTag()),
        ],
      ),
      (
        'Debug looks',
        [('In force', looks.notes.isEmpty ? 'none' : looks.notes.join(', '))],
      ),
      (
        'Build',
        [
          (
            'Mode',
            kDebugMode ? 'debug' : (kProfileMode ? 'profile' : 'release'),
          ),
          ('iOS', Platform.operatingSystemVersion),
          ('Dart', Platform.version.split(' ').first),
          ('Rive', RiveNative.isInitialized ? 'running' : 'off: still picture'),
        ],
      ),
      (
        'Saved on the device',
        _saved.isEmpty
            ? [('Nothing', '—')]
            : [
                for (final MapEntry(:key, :value) in _saved.entries)
                  (key, _savedValue(key, value)),
              ],
      ),
    ];
  }

  /// The saved alarms are a long list of milliseconds: shown as times.
  String _savedValue(String key, Object? value) {
    if (key == 'scheduled' && value is String) {
      try {
        final list = jsonDecode(value) as List;
        if (list.isEmpty) return '[] (off)';
        final times = [
          for (final item in list)
            DateTime.fromMillisecondsSinceEpoch((item as Map)['t'] as int),
        ];
        return '${times.length} alarms, '
            '${_dateTime(times.first)} → ${_dateTime(times.last)}';
      } on Object {
        // Shown as it is.
      }
    }
    return '$value';
  }

  void _copy(List<_Section> sections) {
    final text = [
      for (final (title, rows) in sections) ...[
        '## $title',
        for (final (name, value) in rows) '$name: $value',
        '',
      ],
    ].join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied, ready to paste in a bug report.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sections(context);
    return ListView(
      padding: _padding,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DebugButton(
            label: 'Copy it all',
            icon: Icons.copy_rounded,
            tone: DebugTone.strong,
            onTap: () => _copy(sections),
          ),
        ),
        for (final (title, rows) in sections)
          DebugCard(
            title: title,
            children: [for (final (name, value) in rows) DebugRow(name, value)],
          ),
      ],
    );
  }
}
