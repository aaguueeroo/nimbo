# Nimbo

A soft, cloudy alarm app for iPhone. Pick a window to wake up in and how often
to ring, and Nimbo sets one real system alarm per time.

Example: from 9:00 to 10:30 every 15 minutes rings at 9:00, 9:15, 9:30, 9:45,
10:00, 10:15 and 10:30. With "More alarms at the end" on, one more rings
halfway through the last gap, at 10:22.

- The alarms ring once, for the nearest window, and then switch off.
- They are AlarmKit alarms (iOS 26 or later): they ring in silent mode and
  with a Focus on. "I'm awake" on the ringing screen cancels the ones left.
- English and Spanish.

## Where things are

| Path | What |
| --- | --- |
| `lib/domain/alarm_plan.dart` | The plan and the times it gives. No Flutter. |
| `lib/alarm_controller.dart` | The screen's state: plan, on/off, problems. |
| `lib/platform/alarm_scheduler.dart` | Dart side of the AlarmKit channel. |
| `ios/Runner/AppDelegate.swift` | Native side: AlarmKit. |
| `lib/ui/` | The screen, the sky and the round widgets. |
| `lib/ui/widgets/mascot.dart` | Nimbo, the mascot: plays `assets/rive/nimbo.riv`. |
| `assets/rive/nimbo.riv` | The mascot, exported from the Rive editor. |
| `lib/l10n/` | Texts, English and Spanish. |
| `tool/` | Draws the icon and launch image (`render_brand.dart`). |

## Commands

```sh
flutter test                               # all tests
flutter run                                # on a simulator or iPhone
flutter test tool/render_brand.dart && tool/install_brand.sh   # redraw the icon
```

## The mascot

Nimbo is drawn and animated in Rive (artboard, state machine and view model
are all named `Nimbo`). The app only sets the view model:

| Property | Type | Does |
| --- | --- | --- |
| `on` | boolean | Fills it with air, ready to ring; false lets the air out. |
| `ringing` | boolean | Shakes it while an alarm sounds. |
| `mood` | number | 0 calm, 1 happy, 2 sad, 3 mad (`lib/domain/mascot_mood.dart`). |
| `tap` | trigger | One of four reactions, picked at random in the file. |
| `nope` | trigger | Shakes its head: the alarms can't be set. |
| `bored` | trigger | A yawn or a look around, after a while with no touch. |

After changing it in the Rive editor, export it for the runtime over
`assets/rive/nimbo.riv`, and save a transparent still of the artboard at rest
over `assets/brand/mascot.png` (1024 x 1024): the icon and the launch image
are drawn from it, and so is the mascot where Rive can't run (widget tests).
Then redraw the icon with the command above.
