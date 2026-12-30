import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/enums.dart';
import '../../../core/sfx/sfx_service.dart';
import '../../../core/speech/speech_controller.dart';
import '../../../core/speech/speech_service.dart';

/// Voices available from the active speech engine (for the voice picker).
final _voicesProvider = FutureProvider<List<SpeechVoice>>((ref) {
  return ref.watch(speechServiceProvider).voices();
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final profileName = ref.watch(profileProvider).value?.name ?? 'Profile';

    void update(AppSettings next) =>
        ref.read(profileProvider.notifier).updateSettings(next);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/board'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _SectionHeader('Profile'),
          ListTile(
            leading: const Icon(Icons.person_rounded),
            title: Text(profileName),
            subtitle: const Text('Switch or manage profiles'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(AppRouter.profiles),
          ),
          const Divider(),

          _SectionHeader('Speech'),
          SwitchListTile(
            secondary: const Icon(Icons.chat_bubble_outline_rounded),
            title: const Text('Build sentence on tap'),
            subtitle: const Text('Off: tiles speak immediately. On: tiles build a sentence.'),
            value: settings.buildSentence,
            onChanged: (v) => update(settings.copyWith(buildSentence: v)),
          ),
          const Divider(indent: 16, endIndent: 16),
          _SliderTile(
            label: 'Speech rate',
            value: settings.speechRate,
            min: 0.1,
            max: 1.0,
            onChanged: (v) => update(settings.copyWith(speechRate: v)),
          ),
          _SliderTile(
            label: 'Pitch',
            value: settings.pitch,
            min: 0.5,
            max: 2.0,
            onChanged: (v) => update(settings.copyWith(pitch: v)),
          ),
          _VoicePicker(
            currentVoiceId: settings.voiceId,
            onPicked: (id) => update(settings.copyWith(voiceId: id)),
          ),
          if (settings.buildSentence) ...[
            SwitchListTile(
              title: const Text('Speak each word as you add it'),
              subtitle: const Text('Speaks each tile as it is added to the sentence'),
              value: settings.tapToSpeak,
              onChanged: (v) => update(settings.copyWith(tapToSpeak: v)),
            ),
            SwitchListTile(
              title: const Text('Clear sentence after speaking'),
              value: settings.clearAfterSpeak,
              onChanged: (v) => update(settings.copyWith(clearAfterSpeak: v)),
            ),
          ],
          const Divider(),

          _SectionHeader('Appearance & sensory'),
          ListTile(
            leading: const Icon(Icons.palette_rounded),
            title: const Text('Theme'),
            trailing: DropdownButton<AppThemeMode>(
              value: settings.themeMode,
              onChanged: (v) =>
                  v == null ? null : update(settings.copyWith(themeMode: v)),
              items: [
                for (final m in AppThemeMode.values)
                  DropdownMenuItem(value: m, child: Text(m.label)),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.image_rounded),
            title: const Text('Symbols'),
            trailing: DropdownButton<SymbolDisplayMode>(
              value: settings.symbolDisplayMode,
              onChanged: (v) => v == null
                  ? null
                  : update(settings.copyWith(symbolDisplayMode: v)),
              items: const [
                DropdownMenuItem(
                    value: SymbolDisplayMode.symbolAndText,
                    child: Text('Symbol + text')),
                DropdownMenuItem(
                    value: SymbolDisplayMode.symbolOnly, child: Text('Symbol only')),
                DropdownMenuItem(
                    value: SymbolDisplayMode.textOnly, child: Text('Text only')),
              ],
            ),
          ),
          _SliderTile(
            label: 'Text size',
            value: settings.textScale,
            min: 0.8,
            max: 2.0,
            divisions: 12,
            valueLabel: '${(settings.textScale * 100).round()}%',
            onChanged: (v) => update(settings.copyWith(textScale: v)),
          ),
          _SliderTile(
            label: 'Grid columns',
            value: settings.gridColumns.toDouble(),
            min: 2,
            max: 15,
            divisions: 13,
            valueLabel: settings.gridColumns.toString(),
            onChanged: (v) => update(settings.copyWith(gridColumns: v.round())),
          ),
          _SliderTile(
            label: 'Cell spacing',
            value: settings.gridSpacing,
            min: 2,
            max: 24,
            divisions: 11,
            valueLabel: '${settings.gridSpacing.round()} px',
            onChanged: (v) => update(settings.copyWith(gridSpacing: v)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 2),
            child: Text('Categories board',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          _SliderTile(
            label: 'Category columns',
            value: settings.categoriesGridColumns.toDouble(),
            min: 2,
            max: 15,
            divisions: 13,
            valueLabel: settings.categoriesGridColumns.toString(),
            onChanged: (v) =>
                update(settings.copyWith(categoriesGridColumns: v.round())),
          ),
          _SliderTile(
            label: 'Category spacing',
            value: settings.categoriesGridSpacing,
            min: 2,
            max: 24,
            divisions: 11,
            valueLabel: '${settings.categoriesGridSpacing.round()} px',
            onChanged: (v) =>
                update(settings.copyWith(categoriesGridSpacing: v)),
          ),
          SwitchListTile(
            title: const Text('Reduced motion'),
            subtitle: const Text('Minimise non-essential animation'),
            value: settings.reducedMotion,
            onChanged: (v) => update(settings.copyWith(reducedMotion: v)),
          ),
          SwitchListTile(
            title: const Text('Haptic feedback on tap'),
            value: settings.haptics,
            onChanged: (v) => update(settings.copyWith(haptics: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.flash_on_rounded),
            title: const Text('Bright blink'),
            subtitle: const Text('Flash a bright overlay on the tile when tapped'),
            value: settings.brightBlink,
            onChanged: (v) => update(settings.copyWith(brightBlink: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.music_note_rounded),
            title: const Text('Sound effects'),
            subtitle: const Text('Play a sound when a tile is tapped'),
            value: settings.sfxEnabled,
            onChanged: (v) => update(settings.copyWith(sfxEnabled: v)),
          ),
          if (settings.sfxEnabled)
            _SfxPicker(
              current: settings.sfxSound,
              onPicked: (s) => update(settings.copyWith(sfxSound: s)),
            ),
          _SliderTile(
            label: 'Activation delay',
            value: settings.activationDelayMs.toDouble(),
            min: 0,
            max: 1000,
            divisions: 10,
            valueLabel: '${settings.activationDelayMs} ms',
            onChanged: (v) =>
                update(settings.copyWith(activationDelayMs: v.round())),
          ),
          const Divider(),

          _SectionHeader('Privacy & data'),
          SwitchListTile(
            title: const Text('Keep phrase history'),
            subtitle: const Text('Local only, off by default. Clearable.'),
            value: settings.historyEnabled,
            onChanged: (v) => update(settings.copyWith(historyEnabled: v)),
          ),
          if (!settings.editingLocked)
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Edit board & vocabulary'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(AppRouter.editor),
            ),
          const Divider(),

          _SectionHeader('Edit & navigation'),
          SwitchListTile(
            secondary: const Icon(Icons.lock_rounded),
            title: const Text('Lock editing'),
            subtitle: const Text('Hides all board and tile editing controls'),
            value: settings.editingLocked,
            onChanged: (v) => update(settings.copyWith(editingLocked: v)),
          ),
          ListTile(
            leading: const Icon(Icons.import_export_rounded),
            title: const Text('Backup & restore'),
            subtitle: const Text('Export or import all data as a file'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(AppRouter.backup),
          ),
          const _TtsTestTile(),
          const SizedBox(height: 24),
          const _AttributionFooter(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.valueLabel,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? valueLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(min, max);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 16)),
              Text(valueLabel ?? clamped.toStringAsFixed(2)),
            ],
          ),
          Slider(
            value: clamped,
            min: min,
            max: max,
            divisions: divisions,
            label: valueLabel,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _VoicePicker extends ConsumerWidget {
  const _VoicePicker({required this.currentVoiceId, required this.onPicked});
  final String? currentVoiceId;
  final ValueChanged<String?> onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voicesAsync = ref.watch(_voicesProvider);
    return voicesAsync.when(
      loading: () => const ListTile(
        leading: Icon(Icons.record_voice_over_rounded),
        title: Text('Voice'),
        trailing: SizedBox(
            width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (voices) {
        if (voices.isEmpty) {
          return const ListTile(
            leading: Icon(Icons.record_voice_over_rounded),
            title: Text('Voice'),
            subtitle: Text('Using device default voice'),
          );
        }
        final value = voices.any((v) => v.id == currentVoiceId)
            ? currentVoiceId
            : null;
        return ListTile(
          leading: const Icon(Icons.record_voice_over_rounded),
          title: const Text('Voice'),
          trailing: DropdownButton<String?>(
            value: value,
            hint: const Text('Default'),
            onChanged: onPicked,
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Default')),
              for (final v in voices)
                DropdownMenuItem<String?>(
                  value: v.id,
                  child: Text('${v.name} (${v.locale})',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TtsTestTile extends ConsumerWidget {
  const _TtsTestTile();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.hearing_rounded),
      title: const Text('Test voice'),
      subtitle: const Text('Speak a sample phrase'),
      onTap: () async {
        final result = await ref
            .read(speechControllerProvider)
            .speak('Hello, this is SpeakEasy.');
        if (context.mounted && !result.ok) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(result.errorMessage!)));
        }
      },
    );
  }
}

class _SfxPicker extends ConsumerWidget {
  const _SfxPicker({required this.current, required this.onPicked});
  final String current;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.audiotrack_rounded),
      title: const Text('Sound effect'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButton<String>(
            value: kSfxSounds.contains(current) ? current : kSfxSounds.first,
            onChanged: (v) => v == null ? null : onPicked(v),
            items: [
              for (final s in kSfxSounds)
                DropdownMenuItem(
                  value: s,
                  child: Text(kSfxLabels[s] ?? s),
                ),
            ],
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Preview',
            icon: const Icon(Icons.play_circle_outline_rounded),
            onPressed: () => ref.read(sfxServiceProvider).play(current),
          ),
        ],
      ),
    );
  }
}

class _AttributionFooter extends StatelessWidget {
  const _AttributionFooter();
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        'Symbols use system Unicode emoji. Speech uses your device\'s built-in '
        'text-to-speech. SpeakEasy works offline and requires no account.',
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
