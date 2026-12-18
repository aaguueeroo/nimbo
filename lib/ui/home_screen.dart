import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alarm_controller.dart';
import '../debug/debug_screen.dart';
import '../debug/debug_tools.dart';
import '../debug/secret_tap.dart';
import '../domain/alarm_plan.dart';
import '../domain/sky.dart';
import '../l10n/app_localizations.dart';
import '../platform/alarm_scheduler.dart';
import '../sky_controller.dart';
import 'theme.dart';
import 'time_picker_sheet.dart';
import 'widgets/alarm_icons.dart';
import 'widgets/cloud_background.dart';
import 'widgets/cloud_card.dart';
import 'widgets/mascot.dart';

const _intervals = [5, 10, 15, 20, 30, 60];

/// The strip the mascot shrinks into, and the room under it at rest for
/// the peek of the alarm times.
const _miniHeight = 128.0;
const _peekHeight = 76.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.sky,
    this.debug,
  });

  final AlarmController controller;
  final SkyController sky;

  /// The debug tools, in builds that have them: five quick taps on "nimbo"
  /// at the top open their screen.
  final DebugTools? debug;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Timer? _tick;

  /// Where the screen is between one alarm (0) and several (1). It follows
  /// the finger while sliding, and the plan otherwise.
  late final AnimationController _mode = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  double _modeTarget = 1;
  bool _sliding = false;
  bool _seenLoaded = false;

  final _scroll = ScrollController();
  final _mascot = MascotController();
  bool _pressed = false;
  Drag? _drag;

  /// How far the page scrolls to put the details under the small mascot.
  double _snap = 0;

  AlarmController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_followPlan);
    _followPlan();
    // Keeps "today / tomorrow", the alarms left and the sky in step with
    // the clock: every second while alarms are set, to catch the moment one
    // rings, and every five otherwise.
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      final often = _controller.active || _controller.ringing;
      if (often || timer.tick % 5 == 0) _controller.refresh();
      if (timer.tick % 5 == 0) widget.sky.refresh();
    });
  }

  void _followPlan() {
    if (!_controller.loaded) return;
    final target = _controller.plan.single ? 0.0 : 1.0;
    if (!_seenLoaded) {
      // The saved mode, with no animation on the way in.
      _seenLoaded = true;
      _modeTarget = _mode.value = target;
    } else if (!_sliding && target != _modeTarget) {
      _modeTarget = target;
      _mode.animateTo(target, curve: Curves.easeOutCubic);
    }
  }

  void _selectMode(bool single) {
    if (single == _controller.plan.single) return;
    HapticFeedback.selectionClick();
    _controller.updatePlan(_controller.plan.copyWith(single: single));
  }

  void _slide(DragUpdateDetails details, double width) {
    _sliding = true;
    // Sliding left goes to the next tab, like pages.
    _mode.value -= (details.primaryDelta ?? 0) / (width * 0.55);
  }

  void _endSlide(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final target = velocity < -250
        ? 1.0
        : velocity > 250
        ? 0.0
        : _mode.value.roundToDouble();
    _sliding = false;
    _modeTarget = target;
    _mode.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    _selectMode(target == 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    _controller.texts = AlarmTexts(
      title: l10n.alarmTitle,
      stop: l10n.alarmStop,
      awake: l10n.alarmAwake,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refresh();
      widget.sky.refresh();
      _controller.checkPermission();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _controller.removeListener(_followPlan);
    _mode.dispose();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _format(int minutesOfDay) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minutesOfDay ~/ 60 % 24, minute: minutesOfDay % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  String _formatDate(DateTime time) => _format(time.hour * 60 + time.minute);

  Future<void> _pick({required bool start}) async {
    final plan = _controller.plan;
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePickerSheet(
      context,
      title: start ? l10n.from : l10n.until,
      initialMinutes: start ? plan.startMinutes : plan.endMinutes,
    );
    if (picked == null) return;
    _controller.updatePlan(
      start
          ? plan.copyWith(startMinutes: picked)
          : plan.copyWith(endMinutes: picked),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sky = widget.sky;
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, _mode, sky]),
      builder: (context, _) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: sky.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                // The clock moves the sky a little at a time; a tap on the
                // sun or the moon moves it all the way: one sets, the other
                // rises.
                TweenAnimationBuilder<SkyLook>(
                  tween: _SkyTween(end: sky.look),
                  duration: const Duration(milliseconds: 1600),
                  curve: Curves.easeInOut,
                  builder: (context, look, _) => CloudBackground(look: look),
                ),
                if (_controller.loaded)
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: sky.dark ? 1 : 0),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeInOut,
                    builder: (context, dark, _) =>
                        SafeArea(child: _content(dark)),
                  ),
                _skySwitch(),
              ],
            ),
          ),
        );
      },
    );
  }

  /// A button over the sun or the moon, which are painted on the sky.
  Widget _skySwitch() {
    final l10n = AppLocalizations.of(context);
    final dark = widget.sky.dark;
    return Positioned(
      right: sunFromRight - 44,
      top: sunFromTop - 44,
      width: 88,
      height: 88,
      child: Semantics(
        button: true,
        label: dark ? l10n.switchToDay : l10n.switchToNight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            widget.sky.toggle();
          },
        ),
      ),
    );
  }

  /// A tap on the mascot: it is the switch.
  Future<void> _toggle() async {
    if (_controller.busy) return;
    if (_controller.active) {
      HapticFeedback.mediumImpact();
      _mascot.react();
      _controller.turnOff();
      return;
    }
    if (_controller.tooMany) {
      HapticFeedback.heavyImpact();
      _mascot.refuse();
      _showDetails();
      return;
    }
    HapticFeedback.mediumImpact();
    _mascot.react();
    await _controller.turnOn();
    if (mounted && !_controller.active) {
      HapticFeedback.heavyImpact();
      _mascot.refuse();
    }
  }

  void _showDetails() {
    if (!_scroll.hasClients || _scroll.offset >= _snap - 1) return;
    _scroll.animateTo(
      _snap,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  /// [dark] runs from 0 (a light sky) to 1 (a dark one).
  Widget _content(double dark) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _mascot.notice(),
      child: LayoutBuilder(
        builder: (context, screen) => Column(
          children: [
            // With very large text on a small phone the headline scrolls
            // in its own corner instead of pushing the mascot out.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: screen.maxHeight * 0.45),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: _header(dark),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => _stage(box.biggest, dark),
              ),
            ),
            _issueBar(),
          ],
        ),
      ),
    );
  }

  Widget _header(double dark) {
    final l10n = AppLocalizations.of(context);
    final active = _controller.active;
    final onSky = Sky.onSky(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _wordmark(
            Text(
              l10n.appTitle.toLowerCase(),
              style: nunito(17, 800, onSky.withValues(alpha: 0.7)),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(right: 96),
            // Room for the taller of the two texts, so the mascot doesn't
            // jump when the alarms go on or off.
            child: Stack(
              children: [
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: _headline(!active, onSky),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  child: _headline(active, onSky),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The name at the top: in builds with the debug tools, the hidden way
  /// into their screen.
  Widget _wordmark(Widget name) {
    final debug = widget.debug;
    if (!debugToolsEnabled || debug == null) return name;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SecretTap(
        onUnlock: () => Navigator.of(context).push(
          DebugScreen.route(
            tools: debug,
            controller: _controller,
            sky: widget.sky,
          ),
        ),
        child: name,
      ),
    );
  }

  /// The headline and the line under it, with the alarms on or off.
  Widget _headline(bool active, Color onSky) {
    final l10n = AppLocalizations.of(context);
    final plan = _controller.plan;
    final alarms = _controller.alarms;
    return Column(
      key: ValueKey(active),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            active ? l10n.headlineOn : l10n.headlineOff,
            style: nunito(32, 900, onSky, height: 1.12),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          active && alarms.isNotEmpty
              ? (plan.single
                    ? l10n.sublineOnSingle(_formatDate(alarms.first.time))
                    : l10n.sublineOn(_formatDate(alarms.first.time)))
              : (plan.single ? l10n.sublineOffSingle : l10n.sublineOff),
          style: nunito(16, 600, onSky.withValues(alpha: 0.8), height: 1.3),
        ),
      ],
    );
  }

  /// Everything below the headline. At rest it is the mascot alone, with a
  /// peek of the alarm times at the bottom. Scrolling up brings the details
  /// in from below while the mascot shrinks into a strip under the headline.
  Widget _stage(Size size, double dark) {
    final heroHeight = math.max(size.height - _peekHeight, 0.0);
    final mini = math.min(_miniHeight, heroHeight);
    _snap = size.height - mini;

    final details = SingleChildScrollView(
      controller: _scroll,
      physics: _HeroSnapPhysics(
        snap: _snap,
        parent: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: size.height,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _peek(dark),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.height - mini),
            child: _details(dark),
          ),
        ],
      ),
    );

    return AnimatedBuilder(
      animation: _scroll,
      child: details,
      builder: (context, details) {
        final offset = _scroll.hasClients ? _scroll.offset : 0.0;
        final area = (heroHeight - offset).clamp(mini, heroHeight);
        final shrink = heroHeight == mini
            ? 1.0
            : (heroHeight - area) / (heroHeight - mini);
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRect(clipper: _Below(area), child: details),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: area,
              // What scrolls under the mascot is clipped away, so a drag
              // that starts up here is handed to the page by hand.
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (details) =>
                    _drag = _scroll.position.drag(details, () => _drag = null),
                onVerticalDragUpdate: (details) => _drag?.update(details),
                onVerticalDragEnd: (details) => _drag?.end(details),
                onVerticalDragCancel: () => _drag?.cancel(),
                child: _mascotSwitch(size.width, heroHeight, shrink, dark),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The mascot, as the button that sets the alarms and turns them off.
  /// [shrink] runs from 0 (alone on the screen) to 1 (the strip on top).
  Widget _mascotSwitch(
    double width,
    double heroHeight,
    double shrink,
    double dark,
  ) {
    final l10n = AppLocalizations.of(context);
    final active = _controller.active;
    final label = _controller.plan.single
        ? (active ? l10n.turnOffSingle : l10n.setAlarm)
        : (active ? l10n.turnOff : l10n.setAlarms);
    // The drawing has air around it: let that part spill out of the box.
    final big = math.min(width * 0.96, heroHeight * 0.9);
    final square = lerpDouble(big, _miniHeight * 1.34, shrink)!;
    final caption = (1 - shrink * 3).clamp(0.0, 1.0);
    return Center(
      child: SizedBox(
        width: square * 0.8,
        child: Semantics(
          button: true,
          toggled: active,
          label: label,
          excludeSemantics: true,
          onTap: _toggle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: _toggle,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: OverflowBox(
                      minWidth: square,
                      maxWidth: square,
                      minHeight: square,
                      maxHeight: square,
                      child: Transform.translate(
                        offset: Offset(0, -square * (0.11 + 0.05 * caption)),
                        child: AnimatedScale(
                          scale: _pressed ? 0.94 : 1,
                          duration: const Duration(milliseconds: 110),
                          curve: Curves.easeOut,
                          child: Mascot(
                            controller: _mascot,
                            on: active || _controller.busy,
                            ringing: _controller.ringing,
                            mood: _controller.mood,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (caption > 0)
                  Positioned(
                    bottom: 6,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: caption,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            label,
                            key: ValueKey(label),
                            style: nunito(
                              17,
                              800,
                              Sky.onSky(dark).withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The alarm times, at the bottom of the first screen: what the mascot
  /// will set, and the way down to change it.
  Widget _peek(double dark) {
    final plan = _controller.plan;
    final onSky = Sky.onSky(dark);
    final summary = plan.single
        ? _format(plan.startMinutes)
        : '${_format(plan.startMinutes)} – ${_format(plan.endMinutes)}';
    return Semantics(
      button: true,
      label: summary,
      excludeSemantics: true,
      child: Squish(
        onTap: _showDetails,
        child: Container(
          height: 44,
          padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(22),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AlarmClockIcon(two: !plan.single, color: onSky, size: 20),
                const SizedBox(width: 9),
                Text(summary, style: nunito(16, 800, onSky)),
                Icon(Icons.keyboard_arrow_down_rounded, color: onSky, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(double dark) {
    final l10n = AppLocalizations.of(context);
    final plan = _controller.plan;
    final alarms = _controller.alarms;
    final mode = _mode.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: (details) =>
                _slide(details, constraints.maxWidth),
            onHorizontalDragEnd: _endSlide,
            onHorizontalDragCancel: () =>
                _endSlide(DragEndDetails(primaryVelocity: 0)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ModeTabs(
                  position: mode,
                  singleLabel: l10n.tabSingle,
                  multipleLabel: l10n.tabMultiple,
                  onSelected: _selectMode,
                  ink: Sky.ink,
                  inkSoft: Color.lerp(Sky.inkSoft, Colors.white, dark)!,
                ),
                const SizedBox(height: 14),
                _timeFields(mode, constraints.maxWidth),
              ],
            ),
          ),
        ),
        if (mode > 0)
          ClipRect(
            clipper: _RoomForShadow(mode),
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: Curves.easeInOut.transform(mode),
              child: Opacity(
                opacity: mode,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _intervalCard(plan),
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        CloudCard(child: _preview(alarms)),
      ],
    );
  }

  /// One field for one alarm; for several, the "until" field comes out from
  /// behind it as [mode] goes from 0 to 1.
  Widget _timeFields(double mode, double width) {
    final l10n = AppLocalizations.of(context);
    final plan = _controller.plan;
    final tile = (width - 12) / 2;
    final single = mode < 0.5;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (mode > 0)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: tile,
            child: IgnorePointer(
              ignoring: mode < 1,
              child: Opacity(
                opacity: Curves.easeIn.transform(mode),
                child: _TimeTile(
                  label: l10n.until,
                  time: _format(plan.endMinutes),
                  note: plan.endMinutes < plan.startMinutes
                      ? l10n.nextDay
                      : null,
                  onTap: () => _pick(start: false),
                ),
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width - mode * (tile + 12),
            child: _TimeTile(
              label: single ? l10n.at : l10n.from,
              labelOpacity: (2 * (mode - 0.5).abs()).clamp(0, 1),
              time: _format(plan.startMinutes),
              onTap: () => _pick(start: true),
            ),
          ),
        ),
      ],
    );
  }

  Widget _intervalCard(AlarmPlan plan) {
    final l10n = AppLocalizations.of(context);
    return CloudCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.everyTitle(plan.intervalMinutes),
            style: nunito(17, 800, Sky.ink),
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 6,
            children: [
              for (final minutes in _intervals)
                Expanded(
                  child: _IntervalBubble(
                    minutes: minutes,
                    unit: l10n.minutesShort,
                    selected: minutes == plan.intervalMinutes,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _controller.updatePlan(
                        plan.copyWith(intervalMinutes: minutes),
                      );
                    },
                  ),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Sky.mist),
          ),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.extraTitle, style: nunito(17, 800, Sky.ink)),
                      const SizedBox(height: 2),
                      Text(
                        l10n.extraSubtitle,
                        style: nunito(14, 600, Sky.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CupertinoSwitch(
                  value: plan.extraAtEnd,
                  activeTrackColor: Sky.periwinkle,
                  onChanged: (value) =>
                      _controller.updatePlan(plan.copyWith(extraAtEnd: value)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(List<PlannedAlarm> alarms) {
    final l10n = AppLocalizations.of(context);
    if (_controller.tooMany) {
      return Text(
        l10n.tooMany(
          alarmSlots(_controller.plan).length,
          AlarmController.maxAlarms,
        ),
        style: nunito(15, 700, Sky.peachInk, height: 1.3),
      );
    }
    final now = DateTime.now();
    final isToday = alarms.isNotEmpty && alarms.first.time.day == now.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${l10n.alarmCount(alarms.length)} · '
          '${isToday ? l10n.today : l10n.tomorrow}',
          style: nunito(17, 800, Sky.ink),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final alarm in alarms)
              _AlarmChip(
                time: _formatDate(alarm.time),
                isExtra: alarm.isExtra,
                semanticLabel: alarm.isExtra
                    ? l10n.extraAlarmLabel(_formatDate(alarm.time))
                    : null,
              ),
          ],
        ),
      ],
    );
  }

  Widget _issueBar() {
    final l10n = AppLocalizations.of(context);
    final issue = _controller.issue;
    if (issue == null) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: _IssueBanner(
        message: issue == AlarmIssue.permissionDenied
            ? l10n.permissionDenied
            : l10n.failed,
        action: issue == AlarmIssue.permissionDenied ? l10n.openSettings : null,
        onAction: _controller.openSettings,
      ),
    );
  }
}

class _SkyTween extends Tween<SkyLook> {
  _SkyTween({super.end});

  @override
  SkyLook lerp(double t) => SkyLook.lerp(begin!, end!, t);
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.time,
    required this.onTap,
    this.note,
    this.labelOpacity = 1,
  });

  /// Fades the label out and in while it changes between "At" and "From".
  final double labelOpacity;
  final String label;
  final String time;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: [label, time, ?note].join(', '),
      excludeSemantics: true,
      child: Squish(
        onTap: onTap,
        child: CloudCard(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Opacity(
                        opacity: labelOpacity,
                        child: Text(label, style: nunito(15, 700, Sky.inkSoft)),
                      ),
                    ),
                  ),
                  if (note != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '· $note',
                        overflow: TextOverflow.ellipsis,
                        style: nunito(13, 700, Sky.periwinkleDeep),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(time, style: nunito(36, 900, Sky.ink)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntervalBubble extends StatelessWidget {
  const _IntervalBubble({
    required this.minutes,
    required this.unit,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final String unit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$minutes $unit',
      excludeSemantics: true,
      child: Squish(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          height: 58,
          decoration: BoxDecoration(
            color: selected ? Sky.periwinkle : Sky.mist,
            borderRadius: BorderRadius.circular(23),
            boxShadow: [
              if (selected)
                BoxShadow(
                  color: Sky.periwinkle.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
            ],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$minutes',
                  style: nunito(
                    18,
                    900,
                    selected ? Colors.white : Sky.ink,
                    height: 1.1,
                  ),
                ),
                Text(
                  unit,
                  style: nunito(
                    11,
                    700,
                    selected ? Colors.white : Sky.inkSoft,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlarmChip extends StatelessWidget {
  const _AlarmChip({
    required this.time,
    required this.isExtra,
    this.semanticLabel,
  });

  final String time;
  final bool isExtra;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = isExtra ? Sky.peachInk : Sky.ink;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isExtra ? Sky.peach : Sky.mist,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isExtra) ...[
              Icon(Icons.add_rounded, size: 15, color: ink),
              const SizedBox(width: 2),
            ],
            Text(time, style: nunito(15, 800, ink)),
          ],
        ),
      ),
    );
  }
}

class _IssueBanner extends StatelessWidget {
  const _IssueBanner({required this.message, this.action, this.onAction});

  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
        decoration: BoxDecoration(
          color: Sky.peach,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: nunito(14, 700, Sky.peachInk, height: 1.25),
              ),
            ),
            if (action != null)
              TextButton(
                onPressed: onAction,
                child: Text(action!, style: nunito(14, 900, Sky.peachInk)),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// Clips the interval card while it folds away, leaving room for its shadow.
class _RoomForShadow extends CustomClipper<Rect> {
  const _RoomForShadow(this.mode);

  final double mode;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, 0, size.width + 40, size.height + 46 * mode);

  @override
  bool shouldReclip(_RoomForShadow oldClipper) => oldClipper.mode != mode;
}

/// Hides what scrolls under the mascot.
class _Below extends CustomClipper<Rect> {
  const _Below(this.top);

  final double top;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, top, size.width, size.height);

  @override
  bool shouldReclip(_Below oldClipper) => oldClipper.top != top;
}

/// The page rests in two places only: the mascot alone (0) or the details
/// under the small mascot ([snap] and beyond). Let go in between, it glides
/// to the one it was heading for.
class _HeroSnapPhysics extends ScrollPhysics {
  const _HeroSnapPhysics({required this.snap, super.parent});

  final double snap;

  @override
  _HeroSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _HeroSnapPhysics(snap: snap, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final simulation = super.createBallisticSimulation(position, velocity);
    final pixels = position.pixels;
    final rest = simulation?.x(30) ?? pixels;
    if (rest <= 0 || rest >= snap) return simulation;
    final double target;
    if (pixels > snap) {
      // Flung back up from deep in the details: stop at their top.
      target = snap;
    } else if (velocity.abs() > 180) {
      target = velocity > 0 ? snap : 0;
    } else {
      target = pixels > snap / 2 ? snap : 0;
    }
    final tolerance = toleranceFor(position);
    if ((target - pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
