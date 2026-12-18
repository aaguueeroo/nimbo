import 'alarm_plan.dart';

/// How Nimbo feels about the user still being in bed. [value] is what the
/// Rive file's `mood` property takes.
enum MascotMood {
  calm(0),
  happy(1),
  sad(2),
  mad(3);

  const MascotMood(this.value);

  final int value;
}

/// The mood while the alarms of [plan] are set and [deadline], the last of
/// them, is still to ring.
///
/// Before the window starts Nimbo is calm. Inside it, the mood follows how
/// much of the window is gone: happy for the first third, sad for the
/// second, mad for the last. One alarm alone has no window, so no moods.
MascotMood mascotMood({
  required AlarmPlan plan,
  required DateTime deadline,
  required DateTime now,
}) {
  final window = plan.windowMinutes;
  if (plan.single || window == 0) return MascotMood.calm;
  final left = deadline.difference(now);
  if (left.isNegative) return MascotMood.calm;
  final gone = Duration(minutes: window) - left;
  if (gone.isNegative) return MascotMood.calm;
  final part = gone.inSeconds * 3 ~/ (window * 60);
  return switch (part) {
    0 => MascotMood.happy,
    1 => MascotMood.sad,
    _ => MascotMood.mad,
  };
}
