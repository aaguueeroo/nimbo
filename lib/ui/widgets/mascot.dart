import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rive/rive.dart' as rive;

import '../../domain/mascot_mood.dart';

/// Asks Nimbo, the mascot, to do something. The screen holds one and gives
/// it to [Mascot].
class MascotController {
  _MascotState? _state;

  /// A happy reaction to a tap: one of several, picked at random in the
  /// Rive file, so two taps in a row never look the same.
  void react() => _state?._fire('tap');

  /// Shakes its head: what was asked can't be done.
  void refuse() => _state?._fire('nope');

  /// A yawn or a look around, now: what Nimbo does by itself after
  /// [Mascot.boredAfter] without a touch.
  void bore() => _state?._fire('bored');

  /// The user did something in the app: Nimbo isn't bored yet.
  void notice() => _state?._restartBoredom();

  /// For the debug tools: the Rive controller and view model, once the
  /// file has loaded.
  rive.RiveWidgetController? get debugRive => _state?._rive;
  rive.ViewModelInstance? get debugModel => _state?._model;

  /// For the debug tools: Rive couldn't run, so the still picture shows.
  bool get debugFailed => _state?._failed ?? false;
}

/// Nimbo, the cloudy alarm clock, drawn and animated by assets/rive/nimbo.riv
/// (artboard "Nimbo", state machine "Nimbo", view model "Nimbo").
///
/// [on] fills it with air, ready to ring, or lets the air out. [ringing]
/// shakes it. [mood] is how it feels about the user still being in bed. Left
/// alone for a while when calm, it gets bored.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    required this.controller,
    required this.on,
    this.ringing = false,
    this.mood = MascotMood.calm,
  });

  final MascotController controller;
  final bool on;
  final bool ringing;
  final MascotMood mood;

  /// How long without [MascotController.notice] until Nimbo gets bored.
  static const boredAfter = Duration(seconds: 14);

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> {
  rive.File? _file;
  rive.RiveWidgetController? _rive;
  rive.ViewModelInstance? _model;
  bool _failed = false;
  Timer? _boredom;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _load();
    _restartBoredom();
  }

  Future<void> _load() async {
    try {
      // main() starts Rive. Where it didn't (a widget test), or couldn't,
      // the still picture stands in.
      if (!rive.RiveNative.isInitialized) throw StateError('Rive is off');
      final file = await rive.File.asset(
        'assets/rive/nimbo.riv',
        riveFactory: rive.Factory.rive,
      );
      if (file == null) throw StateError('nimbo.riv could not be read');
      if (!mounted) {
        file.dispose();
        return;
      }
      final controller = rive.RiveWidgetController(file);
      final model = controller.dataBind(rive.DataBind.auto());
      _file = file;
      _rive = controller;
      _model = model;
      // Before the first frame, so it starts in the right state with no
      // animation on the way in.
      _apply();
      setState(() {});
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _apply() {
    final model = _model;
    if (model == null) return;
    model.boolean('on')?.value = widget.on || widget.ringing;
    model.boolean('ringing')?.value = widget.ringing;
    model.number('mood')?.value = widget.mood.value.toDouble();
  }

  void _fire(String trigger) {
    _restartBoredom();
    _model?.trigger(trigger)?.trigger();
  }

  void _restartBoredom() {
    _boredom?.cancel();
    _boredom = Timer(Mascot.boredAfter, () {
      if (!widget.ringing && widget.mood == MascotMood.calm) {
        _model?.trigger('bored')?.trigger();
      }
      _restartBoredom();
    });
  }

  @override
  void didUpdateWidget(Mascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._state = null;
      widget.controller._state = this;
    }
    if (oldWidget.on != widget.on ||
        oldWidget.ringing != widget.ringing ||
        oldWidget.mood != widget.mood) {
      _apply();
      _restartBoredom();
    }
  }

  @override
  void dispose() {
    _boredom?.cancel();
    if (widget.controller._state == this) widget.controller._state = null;
    _model?.dispose();
    _rive?.dispose();
    _file?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _rive;
    return AspectRatio(
      aspectRatio: 1,
      child: controller != null
          ? rive.RiveWidget(controller: controller, fit: rive.Fit.contain)
          : _failed
          ? Image.asset('assets/brand/mascot.png', fit: BoxFit.contain)
          : const SizedBox.expand(),
    );
  }
}
