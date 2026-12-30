import 'dart:io' show Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../core/backup/backup_data.dart';
import '../../../core/backup/google_drive_backup_service.dart';

/// Export / import of the whole vocabulary + settings as a versioned ZIP.
/// Imports are validated before anything is replaced, and roll back on failure
/// so a corrupt archive never destroys existing data (FR-12).
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  final _exportButtonKey = GlobalKey();

  bool get _iCloudAvailable =>
      !kIsWeb && (Platform.isIOS || Platform.isMacOS);

  bool get _googleDriveAvailable => GoogleDriveBackupService.isAvailable;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final data = await ref.read(appRepositoryProvider).exportData();
      final service = ref.read(backupServiceProvider);
      const name = 'speakeasy-backup.zip';
      if (kIsWeb) {
        await FilePicker.saveFile(
          fileName: name,
          bytes: await service.exportToBytes(data),
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      final path = p.join(dir.path, name);
      final file = await service.exportToFile(data, path);
      // iPad requires a non-zero sharePositionOrigin to anchor the popover.
      Rect? origin;
      final box = _exportButtonKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null) {
        origin = box.localToGlobal(Offset.zero) & box.size;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/zip')],
          subject: 'SpeakEasy backup',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      _snack('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Replace all data?'),
        content: const Text(
          'Importing a backup replaces all current profiles, boards and '
          'settings. If the file is invalid, your current data is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final file = picked.files.first;
      final bytes = file.bytes ?? await file.xFile.readAsBytes();
      await ref.read(backupControllerProvider).importFromBytes(bytes);
      if (mounted) _snack('Backup restored successfully');
    } on BackupFormatException catch (e) {
      _snack('Could not restore: ${e.message}. Your data was not changed.');
    } catch (e) {
      _snack('Restore failed: $e. Your data was not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleDriveSave() async {
    setState(() => _busy = true);
    try {
      await ref.read(googleDriveBackupControllerProvider).save();
      if (mounted) _snack('Saved to Google Drive');
    } catch (e) {
      _snack('Google Drive save failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleDriveLoad() async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Replace all data?'),
        content: const Text(
          'Loading from Google Drive replaces all current profiles, boards and '
          'settings with the saved backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(googleDriveBackupControllerProvider).restore();
      if (mounted) _snack('Restored from Google Drive');
    } on BackupFormatException catch (e) {
      _snack('Could not restore: ${e.message}. Your data was not changed.');
    } catch (e) {
      _snack('Google Drive load failed: $e. Your data was not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _iCloudSave() async {
    setState(() => _busy = true);
    try {
      await ref.read(iCloudBackupControllerProvider).save();
      if (mounted) _snack('Saved to iCloud');
    } catch (e) {
      _snack('iCloud save failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _iCloudLoad() async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Replace all data?'),
        content: const Text(
          'Loading from iCloud replaces all current profiles, boards and '
          'settings with the saved backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(iCloudBackupControllerProvider).restore();
      if (mounted) _snack('Restored from iCloud');
    } on BackupFormatException catch (e) {
      _snack('Could not restore: ${e.message}. Your data was not changed.');
    } catch (e) {
      _snack('iCloud load failed: $e. Your data was not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & restore'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/board'),
        ),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Your data stays on this device. Export creates a single file you '
              'can save or share; import restores from one.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: _exportButtonKey,
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Export backup'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Import backup'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            ),
            if (_googleDriveAvailable) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
              const Text(
                'Google Drive',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'Sign in with Google to save or restore your backup from Drive.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _googleDriveSave,
                icon: const Icon(Icons.cloud_upload_rounded),
                label: const Text('Save to Google Drive'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _googleDriveLoad,
                icon: const Icon(Icons.cloud_download_rounded),
                label: const Text('Load from Google Drive'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
            ],
            if (_iCloudAvailable) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
              const Text(
                'iCloud',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'Save your boards and settings to iCloud Drive so you can '
                'restore them on any of your devices.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _iCloudSave,
                icon: const Icon(Icons.cloud_upload_rounded),
                label: const Text('Save to iCloud'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _iCloudLoad,
                icon: const Icon(Icons.cloud_download_rounded),
                label: const Text('Load from iCloud'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}
