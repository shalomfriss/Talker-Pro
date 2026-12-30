import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/models/composer_item.dart';
import '../../../core/models/enums.dart';
import '../../../core/speech/speech_controller.dart';

/// The persistent sentence composer. Shows removable chips, a keyboard entry
/// affordance (FR-09), and an inline Speak control. Stays visible on every
/// board so navigating never disturbs the draft (FR-07).
class ComposerBar extends ConsumerWidget {
  const ComposerBar({super.key, this.onAfterSpeak});

  /// Invoked after a successful speak so the parent can clear if configured.
  final VoidCallback? onAfterSpeak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(composerProvider);
    final symbolMode = ref.watch(settingsProvider).symbolDisplayMode;
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      elevation: 2,
      child: SafeArea(
        top: false,
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            children: [
              _KeyboardButton(onSubmit: (text) {
                ref.read(composerProvider.notifier).addText(text);
              }),
              const SizedBox(width: 8),
              Expanded(
                child: items.isEmpty
                    ? _EmptyHint(theme: theme)
                    : _ChipStrip(items: items, symbolMode: symbolMode),
              ),
              const SizedBox(width: 8),
              _SpeakButton(onAfterSpeak: onAfterSpeak),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.theme});
  final ThemeData theme;
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Tap tiles to build a sentence',
        style: TextStyle(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          fontSize: 18,
        ),
      ),
    );
  }
}

class _ChipStrip extends ConsumerWidget {
  const _ChipStrip({required this.items, required this.symbolMode});
  final List<ComposerItem> items;
  final SymbolDisplayMode symbolMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      label: 'Sentence: ${items.map((e) => e.displayText).join(' ')}',
      container: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _ComposerChip(
                  item: item,
                  showSymbol: symbolMode != SymbolDisplayMode.textOnly,
                  onRemove: () =>
                      ref.read(composerProvider.notifier).removeById(item.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ComposerChip extends StatelessWidget {
  const _ComposerChip({
    required this.item,
    required this.showSymbol,
    required this.onRemove,
  });
  final ComposerItem item;
  final bool showSymbol;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${item.displayText}, remove',
      button: true,
      child: InkWell(
        onTap: onRemove,
        borderRadius: BorderRadius.circular(AppTheme.chipRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            color: AppTheme.pronounGreen.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(AppTheme.chipRadius),
            border: Border.all(color: Colors.black12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSymbol && (item.emoji?.isNotEmpty ?? false)) ...[
                Text(item.emoji!, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 6),
              ],
              Text(
                item.displayText,
                style: const TextStyle(
                  color: AppTheme.tileInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.close, size: 18, color: Colors.black54),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyboardButton extends StatelessWidget {
  const _KeyboardButton({required this.onSubmit});
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Type a word',
      button: true,
      child: IconButton.filledTonal(
        iconSize: 26,
        constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
        onPressed: () async {
          final text = await showDialog<String>(
            context: context,
            builder: (_) => const _TextEntryDialog(),
          );
          if (text != null && text.trim().isNotEmpty) onSubmit(text);
        },
        icon: const Icon(Icons.keyboard),
      ),
    );
  }
}

class _TextEntryDialog extends StatefulWidget {
  const _TextEntryDialog();
  @override
  State<_TextEntryDialog> createState() => _TextEntryDialogState();
}

class _TextEntryDialogState extends State<_TextEntryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Type a word or phrase'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        inputFormatters: [LengthLimitingTextInputFormatter(200)],
        decoration: const InputDecoration(hintText: 'e.g. thank you'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}

class _SpeakButton extends ConsumerWidget {
  const _SpeakButton({this.onAfterSpeak});
  final VoidCallback? onAfterSpeak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasText = ref.watch(composerProvider).isNotEmpty;
    return Semantics(
      label: 'Speak sentence',
      button: true,
      enabled: hasText,
      child: FilledButton(
        // Empty composer disables Speak (FR-03).
        onPressed: hasText
            ? () async {
                final phrase = ref.read(composerProvider.notifier).spokenPhrase;
                final result =
                    await ref.read(speechControllerProvider).speak(phrase);
                if (!context.mounted) return;
                if (!result.ok) {
                  _showError(context, result.errorMessage!);
                } else {
                  onAfterSpeak?.call();
                }
              }
            : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(72, 64),
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        child: const Icon(Icons.play_arrow_rounded, size: 34),
      ),
    );
  }
}

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 5),
      behavior: SnackBarBehavior.floating,
    ));
}
