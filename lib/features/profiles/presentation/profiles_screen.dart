import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/models/profile.dart';

/// Profile management: switch, add, rename, delete, and set a caregiver PIN.
/// Each profile isolates its own settings and vocabulary (acceptance test 12).
class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(allProfilesProvider);
    final activeId = ref.watch(activeProfileIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profiles'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/board'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addProfile(context, ref),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add profile'),
      ),
      body: profilesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load profiles: $e')),
        data: (profiles) => RadioGroup<String>(
          groupValue: activeId,
          onChanged: (id) {
            if (id != null) {
              ref.read(activeProfileIdProvider.notifier).switchTo(id);
            }
          },
          child: ListView(
            children: [
              for (final p in profiles)
                RadioListTile<String>(
                  value: p.id,
                  title: Text(p.name, style: const TextStyle(fontSize: 18)),
                  subtitle: Text(
                    p.hasCaregiverPin ? 'Caregiver PIN set' : 'No caregiver PIN',
                  ),
                  secondary: PopupMenuButton<String>(
                    onSelected: (v) => _onMenu(context, ref, p, v, profiles.length),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(
                        value: 'pin',
                        child: Text(p.hasCaregiverPin ? 'Change/clear PIN' : 'Set PIN'),
                      ),
                      if (profiles.length > 1)
                        const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onMenu(BuildContext context, WidgetRef ref, Profile p,
      String action, int count) async {
    switch (action) {
      case 'rename':
        final name = await _promptText(context, 'Rename profile', p.name);
        if (name != null && name.trim().isNotEmpty) {
          await ref.read(profilesControllerProvider).rename(p.id, name.trim());
        }
      case 'pin':
        await _managePin(context, ref, p);
      case 'delete':
        final ok = await _confirmDelete(context, p.name);
        if (ok == true) {
          await ref.read(profilesControllerProvider).delete(p.id);
        }
    }
  }

  Future<void> _addProfile(BuildContext context, WidgetRef ref) async {
    final name = await _promptText(context, 'New profile name', '');
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(profilesControllerProvider).addProfile(name.trim());
    }
  }

  Future<void> _managePin(BuildContext context, WidgetRef ref, Profile p) async {
    final pin = await showDialog<String?>(
      context: context,
      builder: (_) => _PinDialog(hasPin: p.hasCaregiverPin),
    );
    if (pin == null) return; // cancelled
    // Empty string means "clear PIN".
    await ref.read(profilesControllerProvider).setPin(p.id, pin.isEmpty ? null : pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pin.isEmpty ? 'PIN cleared' : 'PIN updated')),
      );
    }
  }

  Future<String?> _promptText(
      BuildContext context, String title, String initial) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context, String name) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete "$name"?'),
        content: const Text(
          'This removes the profile and all of its boards and vocabulary. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

/// Returns null on cancel, '' to clear the PIN, or a 4–8 digit PIN string.
class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.hasPin});
  final bool hasPin;
  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text;
    if (text.isEmpty) {
      Navigator.of(context).pop(''); // clear
      return;
    }
    if (text.length < 4 || text.length > 8) {
      setState(() => _error = 'PIN must be 4–8 digits');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.hasPin ? 'Change caregiver PIN' : 'Set caregiver PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'The PIN only protects editing. It never blocks communication.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],
            decoration: InputDecoration(
              labelText: '4–8 digit PIN (blank to clear)',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
