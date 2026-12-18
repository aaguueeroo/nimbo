import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../ui/theme.dart';
import '../ui/widgets/cloud_card.dart';

/// The pieces the debug screen is made of, in the app's colors.

/// Values and code, in a typeface where every letter is as wide.
TextStyle mono(double size, Color color) => TextStyle(
  fontFamily: 'Menlo',
  fontFamilyFallback: const ['Courier', 'monospace'],
  fontSize: size,
  color: color,
  height: 1.35,
);

/// A white card for one group of controls.
class DebugCard extends StatelessWidget {
  const DebugCard({
    super.key,
    required this.title,
    required this.children,
    this.note,
    this.trailing,
  });

  final String title;
  final String? note;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: nunito(16, 900, Sky.ink)),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              if (note case final note?)
                Text(note, style: nunito(13, 600, Sky.inkSoft, height: 1.3)),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

/// A switch with what it does next to it.
class DebugSwitch extends StatelessWidget {
  const DebugSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
  });

  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: nunito(15, 800, Sky.ink)),
                if (note case final note?)
                  Text(note, style: nunito(13, 600, Sky.inkSoft, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CupertinoSwitch(
            value: value,
            activeTrackColor: Sky.periwinkle,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// One option out of a few, as a row of pills that wraps.
class DebugChoices<T> extends StatelessWidget {
  const DebugChoices({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.label,
  });

  final String? label;
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        if (label case final label?)
          Text(label, style: nunito(13, 800, Sky.inkSoft)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (option, name) in options)
              DebugPill(
                label: name,
                selected: option == value,
                onTap: () => onChanged(option),
              ),
          ],
        ),
      ],
    );
  }
}

class DebugPill extends StatelessWidget {
  const DebugPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Squish(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Sky.periwinkle : Sky.mist,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            label,
            style: nunito(14, 800, selected ? Colors.white : Sky.ink),
          ),
        ),
      ),
    );
  }
}

enum DebugTone { plain, strong, danger }

/// A round button.
class DebugButton extends StatelessWidget {
  const DebugButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.tone = DebugTone.plain,
  });

  final String label;
  final IconData? icon;
  final DebugTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = switch (tone) {
      DebugTone.plain => (Sky.mist, Sky.ink),
      DebugTone.strong => (Sky.periwinkle, Colors.white),
      DebugTone.danger => (Sky.peach, Sky.peachInk),
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Squish(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon case final icon?) ...[
                  Icon(icon, size: 19, color: ink),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: nunito(15, 800, ink),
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

/// A name and its value, the value in [mono] and selectable.
class DebugRow extends StatelessWidget {
  const DebugRow(this.name, this.value, {super.key, this.highlight = false});

  final String name;
  final String value;

  /// Draws the eye: something is not as it usually is.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(name, style: nunito(14, 700, Sky.inkSoft, height: 1.3)),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: SelectableText(
            value,
            style: mono(13, highlight ? Sky.peachInk : Sky.ink),
          ),
        ),
      ],
    );
  }
}
