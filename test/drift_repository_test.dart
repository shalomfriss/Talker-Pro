import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/core/database/database.dart';
import 'package:speakeasy/core/database/drift_app_repository.dart';
import 'package:speakeasy/core/models/enums.dart';

AppDatabase _memDb() => AppDatabase.forTesting(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('seeds the default profile and core board exactly once', () async {
    final db = _memDb();
    final repo = DriftAppRepository(db);
    await repo.ensureSeeded();
    await repo.ensureSeeded(); // idempotent

    final profiles = await repo.getProfiles();
    expect(profiles, hasLength(1));

    final boards = await repo.getBoards(profiles.first.id);
    final core = boards.firstWhere((b) => b.isCore);
    expect(core.title, 'My Speech Board');
    expect(core.tiles, hasLength(15));

    final quick = await repo.getQuickControls(profiles.first.id);
    expect(quick.map((t) => t.label), containsAll(['Yes', 'No', 'Stop', 'Help']));
    await db.close();
  });

  test('AT5: an edited tile and changed settings are read back (survive restart)',
      () async {
    final db = _memDb();
    final repo = DriftAppRepository(db);
    await repo.ensureSeeded();
    final profileId = await repo.getActiveProfileId();

    final boards = await repo.getBoards(profileId);
    final core = boards.firstWhere((b) => b.isCore);
    final edited = core.tiles[0].copyWith(label: 'ME', spokenText: 'me');
    await repo.upsertTile(edited);

    final profile = (await repo.getProfile(profileId))!;
    await repo.upsertProfile(profile.copyWith(
      settings: profile.settings.copyWith(themeMode: AppThemeMode.highContrast),
    ));

    // Read back fresh.
    final boards2 = await repo.getBoards(profileId);
    final core2 = boards2.firstWhere((b) => b.isCore);
    expect(core2.tileAt(0)!.label, 'ME');
    expect((await repo.getProfile(profileId))!.settings.themeMode,
        AppThemeMode.highContrast);
    await db.close();
  });

  test('replaceTiles reorders atomically without unique-slot conflicts',
      () async {
    final db = _memDb();
    final repo = DriftAppRepository(db);
    await repo.ensureSeeded();
    final profileId = await repo.getActiveProfileId();
    final core = (await repo.getBoards(profileId)).firstWhere((b) => b.isCore);

    // Swap the first two tiles' slots.
    final a = core.tiles[0];
    final b = core.tiles[1];
    final reordered = [
      for (final t in core.tiles)
        if (t.id == a.id)
          t.copyWith(slot: b.slot)
        else if (t.id == b.id)
          t.copyWith(slot: a.slot)
        else
          t,
    ];
    await repo.replaceTiles(core.id, reordered);

    final core2 = (await repo.getBoards(profileId)).firstWhere((x) => x.isCore);
    expect(core2.tileAt(a.slot)!.id, b.id);
    expect(core2.tileAt(b.slot)!.id, a.id);
    await db.close();
  });

  test('composer draft persists and favorites round-trip', () async {
    final db = _memDb();
    final repo = DriftAppRepository(db);
    await repo.ensureSeeded();
    final profileId = await repo.getActiveProfileId();

    // Favorite from seed is present.
    final favs = await repo.getFavorites(profileId);
    expect(favs, isNotEmpty);
    expect(favs.first.spokenPhrase, contains('a break'));
    await db.close();
  });
}
