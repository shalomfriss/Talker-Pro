import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:speakeasy/core/assets/image_store.dart';
import 'package:speakeasy/core/backup/backup_data.dart';
import 'package:speakeasy/core/backup/backup_service.dart';
import 'package:speakeasy/core/data/in_memory_app_repository.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('speakeasy_backup_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('AT6: export then import round-trips data and a custom image', () async {
    final repo = InMemoryAppRepository();
    await repo.ensureSeeded();
    final profileId = await repo.getActiveProfileId();
    final imageStore = ImageStore(baseDir: tempDir);

    // Attach a custom photo to the first core tile.
    final srcImage = File(p.join(tempDir.path, 'photo.png'));
    await srcImage.writeAsBytes(List<int>.generate(512, (i) => i % 256));
    final storedPath = await imageStore.importFromPath(srcImage.path);
    final core = (await repo.getBoards(profileId)).firstWhere((b) => b.isCore);
    await repo.upsertTile(core.tiles.first.copyWith(assetRef: storedPath));

    // Export to a ZIP.
    final data = await repo.exportData();
    final service = BackupService(imageStore);
    final zipPath = p.join(tempDir.path, 'backup.zip');
    final zip = await service.exportToFile(data, zipPath);
    expect(await zip.exists(), isTrue);

    // Import into a fresh repository.
    final restored = await service.importFromBytes(await zip.readAsBytes());
    final repo2 = InMemoryAppRepository();
    await repo2.importData(restored);

    final profiles2 = await repo2.getProfiles();
    expect(profiles2, hasLength(1));
    final core2 =
        (await repo2.getBoards(profiles2.first.id)).firstWhere((b) => b.isCore);
    final restoredRef = core2.tiles.first.assetRef;
    expect(restoredRef, isNotNull);
    expect(await File(restoredRef!).exists(), isTrue);
    expect(await File(restoredRef).readAsBytes(),
        await srcImage.readAsBytes()); // image bytes preserved
  });

  test('AT6: a corrupt archive fails validation without throwing data away',
      () async {
    final repo = InMemoryAppRepository();
    await repo.ensureSeeded();
    final before = await repo.getProfiles();

    final service = BackupService(ImageStore(baseDir: tempDir));
    // Garbage bytes are not a valid ZIP.
    expect(
      () => service.importFromBytes(List<int>.filled(64, 7)),
      throwsA(isA<BackupFormatException>()),
    );

    // Existing data is untouched (import never ran).
    final after = await repo.getProfiles();
    expect(after.map((p) => p.id), before.map((p) => p.id));
  });

  test('AT6: manifest from a newer schema version is rejected', () async {
    // Build a minimal valid-looking manifest but with a future schema version.
    final data = BackupData(
      profiles: const [],
      boards: const [],
      quickControls: const {},
      favorites: const [],
      activeProfileId: '',
    );
    final manifest = data.toManifest();
    manifest['schemaVersion'] = kBackupSchemaVersion + 1;
    expect(
      () => BackupData.validateManifest(manifest),
      throwsA(isA<BackupFormatException>()),
    );
  });
}
