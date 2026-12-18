import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'theme.dart';
import 'widgets/cloud_card.dart';

/// Asks for a time of day in a round sheet. Returns minutes after midnight,
/// or null when the sheet is dismissed.
Future<int?> showTimePickerSheet(
  BuildContext context, {
  required String title,
  required int initialMinutes,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Sky.ink.withValues(alpha: 0.35),
    builder: (context) =>
        _TimePickerSheet(title: title, initialMinutes: initialMinutes),
  );
}

class _TimePickerSheet extends StatefulWidget {
  const _TimePickerSheet({required this.title, required this.initialMinutes});

  final String title;
  final int initialMinutes;

  @override
  State<_TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<_TimePickerSheet> {
  late int _minutes = widget.initialMinutes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: nunito(19, 900, Sky.ink)),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: nunito(24, 800, Sky.ink),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                    initialDateTime: DateTime(2000, 1, 1, 0, _minutes),
                    onDateTimeChanged: (value) =>
                        _minutes = value.hour * 60 + value.minute,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              button: true,
              label: l10n.done,
              excludeSemantics: true,
              child: Squish(
                onTap: () => Navigator.of(context).pop(_minutes),
                child: Container(
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Sky.periwinkle,
                    borderRadius: BorderRadius.circular(29),
                  ),
                  child: Text(l10n.done, style: nunito(18, 900, Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
