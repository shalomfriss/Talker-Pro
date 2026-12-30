import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme.dart';
import '../../../../core/models/tile.dart';
import '../../../../core/speech/speech_controller.dart';

/// Persistent Yes / No / Stop / Help controls plus a clearly-separated
/// stop-speech control. These speak immediately, never add to the composer,
/// and are available on every communication board (FR-06, acceptance test 4).
class QuickControlsBar extends ConsumerWidget {
  const QuickControlsBar({super.key, this.axis = Axis.horizontal});

  final Axis axis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controlsAsync = ref.watch(quickControlsProvider);
    final controls = controlsAsync.value ?? const <Tile>[];

    final children = <Widget>[
      for (final t in controls)
        _QuickButton(
          label: t.label,
          emoji: t.emoji,
          onTap: () => _speakImmediate(context, ref, t.effectiveSpokenText),
        ),
      // Stop-speech is a distinct control (does NOT speak the word "stop").
      _QuickButton(
        label: 'Stop speech',
        emoji: '🔇',
        emphasised: false,
        onTap: () => ref.read(speechControllerProvider).stop(),
        semanticOverride: 'Stop speaking',
      ),
    ];

    if (axis == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in children)
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: c),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: children,
    );
  }

  Future<void> _speakImmediate(
      BuildContext context, WidgetRef ref, String text) async {
    final result = await ref.read(speechControllerProvider).speak(text);
    if (context.mounted && !result.ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(result.errorMessage!),
          behavior: SnackBarBehavior.floating,
        ));
    }
  }
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.label,
    required this.onTap,
    this.emoji,
    this.emphasised = true,
    this.semanticOverride,
  });

  final String label;
  final String? emoji;
  final VoidCallback onTap;
  final bool emphasised;
  final String? semanticOverride;

  @override
  Widget build(BuildContext context) {
    final bg = emphasised ? AppTheme.urgentPink : Theme.of(context).colorScheme.surface;
    return Semantics(
      label: semanticOverride ?? label,
      button: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.chipRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.chipRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 72),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.chipRadius),
              border: Border.all(
                color: emphasised ? const Color(0xFFD98A8A) : Colors.white24,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (emoji != null) Text(emoji!, style: const TextStyle(fontSize: 22)),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: emphasised ? AppTheme.tileInk : null,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
