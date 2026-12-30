import 'dart:io';

import 'package:icloud_storage/icloud_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/app_repository.dart';
import 'backup_service.dart';

const String kICloudContainerId = 'iCloud.com.speakeasy.speakeasy';
const String _kBackupFileName = 'speakeasy-backup.zip';

/// Saves and loads the full app backup to/from the app's iCloud Documents
/// container. Only available on iOS/macOS — callers must guard with
/// [ICloudBackupService.isAvailable].
class ICloudBackupService {
  ICloudBackupService(this._backupService, this._repo);

  final BackupService _backupService;
  final AppRepository _repo;

  static bool get isAvailable =>
      !_kIsWeb && (Platform.isIOS || Platform.isMacOS);

  /// Exports all app data and uploads it to iCloud Drive as a ZIP.
  Future<void> save({void Function(double progress)? onProgress}) async {
    final data = await _repo.exportData();
    final bytes = await _backupService.exportToBytes(data);

    final tempDir = await getTemporaryDirectory();
    final tempFile = File(p.join(tempDir.path, _kBackupFileName));
    await tempFile.writeAsBytes(bytes);

    try {
      await ICloudStorage.upload(
        containerId: kICloudContainerId,
        filePath: tempFile.path,
        destinationRelativePath: _kBackupFileName,
        onProgress: onProgress != null
            ? (stream) => stream.listen(onProgress)
            : null,
      );
    } finally {
      if (await tempFile.exists()) await tempFile.delete();
    }
  }

  /// Downloads the backup ZIP from iCloud and returns its raw bytes for the
  /// caller to pass to [BackupService.importFromBytes].
  Future<List<int>> load({void Function(double progress)? onProgress}) async {
    final tempDir = await getTemporaryDirectory();
    final tempFile = File(p.join(tempDir.path, 'icloud-dl-$_kBackupFileName'));

    await ICloudStorage.download(
      containerId: kICloudContainerId,
      relativePath: _kBackupFileName,
      destinationFilePath: tempFile.path,
      onProgress: onProgress != null
          ? (stream) => stream.listen(onProgress)
          : null,
    );

    final bytes = await tempFile.readAsBytes();
    if (await tempFile.exists()) await tempFile.delete();
    return bytes;
  }

  /// Returns true when a backup file exists in the iCloud container.
  Future<bool> get hasBackup async {
    try {
      final files = await ICloudStorage.gather(
        containerId: kICloudContainerId,
      );
      return files.any((f) => f.relativePath == _kBackupFileName);
    } catch (_) {
      return false;
    }
  }
}

// Compile-time web guard — avoids a dart:io Platform import on web.
const bool _kIsWeb = bool.fromEnvironment('dart.library.js_interop');
