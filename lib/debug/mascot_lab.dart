import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;

import '../alarm_controller.dart';
import '../domain/mascot_mood.dart';
import '../domain/sky.dart';
import '../l10n/app_localizations.dart';
import '../sky_controller.dart';
import '../ui/theme.dart';
import '../ui/widgets/cloud_background.dart';
import '../ui/widgets/mascot.dart';
import '../ui/widgets/mascot_button.dart';
import 'debug_tools.dart';
import 'debug_widgets.dart';

/// One state of the alarm, as the mascot shows it.
class MascotPose {
  const MascotPose(
    this.name,
    this.about, {
    this.mood = MascotMood.calm,
    this.ringing = false,
  });

  final String name;
  final String about;
  final MascotMood mood;
  final bool ringing;
}

/// With the alarm off.
const offPose = MascotPose('Off', 'No alarms set: out of air.');

/// With the alarm on, in the order a tap on the mascot goes through them.
const onPoses = [
  MascotPose('Calm', "Alarms set. The window hasn't started yet."),
  MascotPose('Happy', 'The first third of the window.', mood: MascotMood.happy),
  MascotPose('Sad', 'The second third: still in bed.', mood: MascotMood.sad),
  MascotPose('Mad', 'The last third: get up!', mood: MascotMood.mad),
  MascotPose('Ringing', 'An alarm is sounding: it shakes.', ringing: true),
];

/// The strip the home screen's mascot shrinks into.
const _stripHeight = 128.0;

/// The first tab of the debug screen: the mascot, drawn as the home screen
/// draws it, on the app's sky. The switch turns the alarm on and off; a tap
/// on the mascot goes to the next state. Nothing here touches the real
/// alarms.
class MascotLab extends StatefulWidget {
  const MascotLab({
    super.key,
    required this.tools,
    required this.controller,
    required this.sky,
  });

  final DebugTools tools;
  final AlarmController controller;
  final SkyController sky;

  @override
  State<MascotLab> createState() => _MascotLabState();
}

class _MascotLabState extends State<MascotLab> {
  final _mascot = MascotController();
  bool _on = false;
  int _pose = 0;
  double _shrink = 0;
  bool _paused = false;
  bool _playing = false;

  MascotPose get _current => _on ? onPoses[_pose] : offPose;

  void _setOn(bool on) {
    HapticFeedback.selectionClick();
    _mascot.notice();
    setState(() {
      _on = on;
      _pose = 0;
    });
  }

  /// A tap on the mascot. Off, it reacts as it does on the home screen.
  void _next() {
    if (!_on) {
      HapticFeedback.mediumImpact();
      _mascot.react();
      return;
    }
    _step(1);
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    setState(() => _pose = (_pose + by) % onPoses.length);
  }

  /// Every state of a night in a row, to check the moves between them.
  Future<void> _playNight() async {
    if (_playing) return;
    setState(() => _playing = true);
    Future<bool> wait(int milliseconds) async {
      await Future<void>.delayed(
        Duration(milliseconds: (milliseconds * timeDilation).round()),
      );
      return mounted;
    }

    setState(() => _on = false);
    if (!await wait(400)) return;
    _mascot.react();
    if (!await wait(700)) return;
    for (var pose = 0; pose < onPoses.length; pose++) {
      setState(() {
        _on = true;
        _pose = pose;
      });
      if (!await wait(pose == onPoses.length - 1 ? 4000 : 2600)) return;
    }
    // "I'm awake".
    setState(() {
      _on = false;
      _pose = 0;
      _playing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sky = widget.sky;
    return ListenableBuilder(
      listenable: Listenable.merge([sky, widget.tools.looks]),
      builder: (context, _) => Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<SkyLook>(
            tween: _SkyTween(end: sky.look),
            duration: const Duration(milliseconds: 1600),
            curve: Curves.easeInOut,
            builder: (context, look, _) => CloudBackground(look: look),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(end: sky.dark ? 1 : 0),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
            builder: (context, dark, _) => Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _mascot.notice(),
              child: LayoutBuilder(
                builder: (context, box) => ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _header(dark),
                    _stage(box.maxWidth, dark),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      child: _controls(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Where the home screen has its headline: which state shows, and the
  /// switch.
  Widget _header(double dark) {
    final onSky = Sky.onSky(dark);
    final pose = _current;
    return Padding(
      // Room for the sun or the moon, as on the home screen.
      padding: const EdgeInsets.fromLTRB(20, 14, 96, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _on
                          ? '${pose.name} · ${_pose + 1} of ${onPoses.length}'
                          : pose.name,
                      style: nunito(18, 900, Sky.ink),
                    ),
                  ),
                ),
              ),
              if (_on) ...[
                const SizedBox(width: 4),
                _arrow(Icons.chevron_left_rounded, 'Previous state', -1, onSky),
                _arrow(Icons.chevron_right_rounded, 'Next state', 1, onSky),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pose.about,
            style: nunito(16, 700, onSky.withValues(alpha: 0.85), height: 1.3),
          ),
          const SizedBox(height: 10),
          MergeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Alarm', style: nunito(17, 900, onSky)),
                const SizedBox(width: 10),
                CupertinoSwitch(
                  value: _on,
                  activeTrackColor: Sky.periwinkle,
                  onChanged: _playing ? null : _setOn,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _arrow(IconData icon, String label, int by, Color color) {
    return IconButton(
      tooltip: label,
      onPressed: _playing ? null : () => _step(by),
      icon: Icon(icon, color: color, size: 30),
    );
  }

  /// The mascot, at the size and place it has on the home screen.
  Widget _stage(double width, double dark) {
    final l10n = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    // As on the home screen: the screen less the bars, the headline and
    // the peek of the alarm times under the mascot.
    final heroHeight = math.max(
      media.size.height - media.padding.vertical - 180 - 76,
      280.0,
    );
    final single = widget.controller.plan.single;
    final pose = _current;
    return Column(
      children: [
        SizedBox(
          height: heroHeight,
          child: MascotButton(
            controller: _mascot,
            width: width,
            heroHeight: heroHeight,
            stripHeight: _stripHeight,
            shrink: _shrink,
            dark: dark,
            label: single
                ? (_on ? l10n.turnOffSingle : l10n.setAlarm)
                : (_on ? l10n.turnOff : l10n.setAlarms),
            toggled: _on,
            on: _on,
            ringing: _on && pose.ringing,
            mood: _on ? pose.mood : MascotMood.calm,
            onTap: _playing ? () {} : _next,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Text(
            _on
                ? 'Tap Nimbo for the next state.'
                : 'Turn the alarm on, then tap Nimbo to go through its '
                      'states.',
            textAlign: TextAlign.center,
            style: nunito(14, 700, Sky.onSky(dark).withValues(alpha: 0.7)),
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    final looks = widget.tools.looks;
    final rive = _mascot.debugRive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DebugCard(
          title: 'Reactions',
          note:
              'One-off moves from the Rive file. Bored also comes by itself '
              'after ${Mascot.boredAfter.inSeconds} s without a touch, while '
              'calm.',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                DebugButton(
                  label: 'Tap',
                  icon: Icons.touch_app_rounded,
                  onTap: _mascot.react,
                ),
                DebugButton(
                  label: 'Nope',
                  icon: Icons.block_rounded,
                  onTap: _mascot.refuse,
                ),
                DebugButton(
                  label: 'Bored',
                  icon: Icons.bedtime_rounded,
                  onTap: _mascot.bore,
                ),
              ],
            ),
            Text(
              'Tap plays one of four reactions, picked at random.',
              style: nunito(13, 600, Sky.inkSoft, height: 1.3),
            ),
            DebugButton(
              label: _playing ? 'Playing…' : 'Play a whole night',
              icon: Icons.play_arrow_rounded,
              tone: DebugTone.strong,
              onTap: _playing ? null : _playNight,
            ),
            Text(
              'Off, a tap, then every state with the alarm on, and off again '
              'as with "I\'m awake".',
              style: nunito(13, 600, Sky.inkSoft, height: 1.3),
            ),
          ],
        ),
        DebugCard(
          title: 'Sky',
          note: 'The whole app gets this sky, until you tap the sun or moon.',
          children: [
            DebugChoices<int?>(
              options: [(null, 'Clock'), ...skyPresets],
              value: debugSkyMinutes(widget.sky),
              onChanged: (minutes) => setDebugSky(widget.sky, minutes),
            ),
          ],
        ),
        DebugCard(
          title: 'Size',
          note: 'Alone on the screen, or in the strip on top of the details.',
          children: [
            Slider(
              value: _shrink,
              onChanged: (value) => setState(() => _shrink = value),
            ),
            Row(
              children: [
                Text('Alone', style: nunito(13, 700, Sky.inkSoft)),
                const Spacer(),
                Text('In the strip', style: nunito(13, 700, Sky.inkSoft)),
              ],
            ),
          ],
        ),
        DebugCard(
          title: 'Playback',
          children: [
            DebugSwitch(
              label: 'Pause the mascot',
              value: _paused,
              onChanged: rive == null
                  ? null
                  : (paused) {
                      rive.active = !paused;
                      setState(() => _paused = paused);
                    },
            ),
            DebugChoices<double>(
              label: 'Slow motion, for the whole app',
              options: const [(1, 'Off'), (2, '2×'), (5, '5×'), (10, '10×')],
              value: looks.slowMotion,
              onChanged: (value) => looks.slowMotion = value,
            ),
            Row(
              children: [
                Image.asset('assets/brand/mascot.png', width: 96, height: 96),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'The still picture: the icon and the launch screen are '
                    'drawn from it, and it stands in where Rive can\'t run.',
                    style: nunito(13, 600, Sky.inkSoft, height: 1.3),
                  ),
                ),
              ],
            ),
          ],
        ),
        _ModelInspector(mascot: _mascot),
      ],
    );
  }
}

class _SkyTween extends Tween<SkyLook> {
  _SkyTween({super.end});

  @override
  SkyLook lerp(double t) => SkyLook.lerp(begin!, end!, t);
}

/// Every property of the Rive view model, live. The ones the app sets are
/// only shown; any other gets a control, to try it before the app uses it.
class _ModelInspector extends StatefulWidget {
  const _ModelInspector({required this.mascot});

  final MascotController mascot;

  @override
  State<_ModelInspector> createState() => _ModelInspectorState();
}

class _ModelInspectorState extends State<_ModelInspector> {
  /// What the app drives through [Mascot] and [MascotController].
  static const _driven = {'on', 'ringing', 'mood', 'tap', 'nope', 'bored'};

  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mascot = widget.mascot;
    final controller = mascot.debugRive;
    final model = mascot.debugModel;
    if (controller == null || model == null || model.isDisposed) {
      return DebugCard(
        title: 'Rive',
        children: [
          Text(
            mascot.debugFailed
                ? "Rive can't run here, so the still picture shows."
                : 'Loading nimbo.riv…',
            style: nunito(14, 700, Sky.inkSoft),
          ),
        ],
      );
    }
    return DebugCard(
      title: 'Rive',
      note:
          'Live values from nimbo.riv. The app sets on, ringing and mood, '
          'and fires tap, nope and bored.',
      children: [
        DebugRow('Artboard', controller.artboard.name),
        DebugRow('State machine', controller.stateMachine.name),
        DebugRow('View model', model.name),
        const Divider(height: 1, color: Sky.mist),
        for (final property in model.properties)
          _property(model, property, controller.file),
      ],
    );
  }

  Widget _property(
    rive.ViewModelInstance model,
    rive.ViewModelProperty property,
    rive.File file,
  ) {
    final name = property.name;
    final free = !_driven.contains(name);
    final type = property.type.name;
    switch (property.type) {
      case rive.DataType.boolean:
        final value = model.boolean(name);
        return _line(
          name,
          type,
          '${value?.value}',
          free && value != null
              ? CupertinoSwitch(
                  value: value.value,
                  activeTrackColor: Sky.periwinkle,
                  onChanged: (on) => setState(() => value.value = on),
                )
              : null,
        );
      case rive.DataType.number:
        final value = model.number(name);
        final shown = value == null ? '—' : _number(value.value);
        final mood = name == 'mood' && value != null
            ? MascotMood.values
                  .where((mood) => mood.value == value.value.round())
                  .map((mood) => ' (${mood.name})')
                  .firstOrNull
            : null;
        return _line(
          name,
          type,
          '$shown${mood ?? ''}',
          free && value != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stepper(Icons.remove_rounded, () => value.value -= 1),
                    _stepper(Icons.add_rounded, () => value.value += 1),
                  ],
                )
              : null,
        );
      case rive.DataType.trigger:
        final value = model.trigger(name);
        return _line(
          name,
          type,
          '—',
          free && value != null
              ? TextButton(onPressed: value.trigger, child: const Text('Fire'))
              : null,
        );
      case rive.DataType.enumType:
        final value = model.enumerator(name);
        final options = [
          for (final kind in file.enums)
            if (kind.name == value?.enumType) ...kind.values,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            _line(name, type, value?.value ?? '—', null),
            if (free && value != null && options.isNotEmpty)
              DebugChoices<String>(
                options: [for (final option in options) (option, option)],
                value: value.value,
                onChanged: (option) => setState(() => value.value = option),
              ),
          ],
        );
      case rive.DataType.string:
        return _line(name, type, '"${model.string(name)?.value ?? ''}"', null);
      case rive.DataType.color:
        final color = model.color(name)?.value;
        return _line(
          name,
          type,
          color == null
              ? '—'
              : '#${color.toARGB32().toRadixString(16).padLeft(8, '0')}',
          color == null
              ? null
              : Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Sky.mist, width: 2),
                  ),
                ),
        );
      default:
        return _line(name, type, '—', null);
    }
  }

  Widget _line(String name, String type, String value, Widget? control) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: nunito(15, 800, Sky.ink)),
              Text(type, style: nunito(12, 700, Sky.inkSoft)),
            ],
          ),
        ),
        Expanded(flex: 2, child: Text(value, style: mono(13, Sky.ink))),
        ?control,
      ],
    );
  }

  Widget _stepper(IconData icon, VoidCallback change) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      onPressed: () => setState(change),
      icon: Icon(icon, color: Sky.periwinkleDeep),
    );
  }

  static String _number(double value) => value == value.roundToDouble()
      ? '${value.round()}'
      : value.toStringAsFixed(2);
}
