import 'package:drift/drift.dart';

import '../backup/backup_data.dart';
import '../data/app_repository.dart';
import '../models/app_settings.dart';
import '../models/board.dart';
import '../models/composer_item.dart';
import '../models/enums.dart';
import '../models/profile.dart';
import '../models/seed_data.dart';
import '../models/tile.dart';
import 'database.dart';

const _activeProfileKey = 'activeProfileId';

/// Drift/SQLite-backed [AppRepository]. All edits that touch multiple rows run
/// inside transactions (spec: "Use database transactions for edits/import").
class DriftAppRepository implements AppRepository {
  DriftAppRepository(this._db);

  final AppDatabase _db;

  // --- Seeding -------------------------------------------------------------
  @override
  Future<void> ensureSeeded() async {
    final count = await _db.managers.profiles.count();
    if (count > 0) return;

    final bundle = SeedData.build();
    await _db.transaction(() async {
      await _insertProfile(bundle.profile);
      for (final board in bundle.boards) {
        await _db.into(_db.boards).insert(_boardCompanion(board));
        for (final tile in board.tiles) {
          await _db.into(_db.tiles).insert(_tileCompanion(tile));
        }
      }
      for (final qc in bundle.quickControls) {
        await _db.into(_db.quickControls).insert(_quickCompanion(bundle.profile.id, qc));
      }
      for (final fav in bundle.favorites) {
        await _db.into(_db.favorites).insert(_favoriteCompanion(fav));
      }
      await _setMeta(_activeProfileKey, bundle.profile.id);
    });
  }

  // --- Profiles ------------------------------------------------------------
  @override
  Future<List<Profile>> getProfiles() async {
    final rows = await _db.select(_db.profiles).get();
    return rows.map(_toProfile).toList();
  }

  @override
  Future<Profile?> getProfile(String id) async {
    final row = await (_db.select(_db.profiles)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toProfile(row);
  }

  @override
  Future<void> upsertProfile(Profile profile) =>
      _db.into(_db.profiles).insertOnConflictUpdate(_profileCompanion(profile));

  @override
  Future<void> deleteProfile(String id) async {
    await (_db.delete(_db.profiles)..where((t) => t.id.equals(id))).go();
    final active = await getActiveProfileId();
    if (active == id) {
      final remaining = await getProfiles();
      await _setMeta(_activeProfileKey, remaining.isEmpty ? '' : remaining.first.id);
    }
  }

  @override
  Future<String> getActiveProfileId() async {
    final meta = await _getMeta(_activeProfileKey);
    if (meta != null && meta.isNotEmpty) return meta;
    final profiles = await getProfiles();
    return profiles.isEmpty ? '' : profiles.first.id;
  }

  @override
  Future<void> setActiveProfileId(String id) => _setMeta(_activeProfileKey, id);

  // --- Boards & tiles ------------------------------------------------------
  @override
  Future<List<Board>> getBoards(String profileId) async {
    final boardRows = await (_db.select(_db.boards)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    final tileRows = await (_db.select(_db.tiles)
          ..orderBy([(t) => OrderingTerm(expression: t.slot)]))
        .get();
    final tilesByBoard = <String, List<Tile>>{};
    for (final tr in tileRows) {
      tilesByBoard.putIfAbsent(tr.boardId, () => []).add(_toTile(tr));
    }
    final boards = boardRows
        .map((b) => _toBoard(b, tilesByBoard[b.id] ?? const []))
        .toList();
    boards.sort((a, b) {
      if (a.isCore != b.isCore) return a.isCore ? -1 : 1;
      return a.title.compareTo(b.title);
    });
    return boards;
  }

  @override
  Future<Board?> getBoard(String boardId) async {
    final row = await (_db.select(_db.boards)..where((t) => t.id.equals(boardId)))
        .getSingleOrNull();
    if (row == null) return null;
    final tiles = await (_db.select(_db.tiles)
          ..where((t) => t.boardId.equals(boardId))
          ..orderBy([(t) => OrderingTerm(expression: t.slot)]))
        .get();
    return _toBoard(row, tiles.map(_toTile).toList());
  }

  @override
  Future<void> upsertBoard(Board board) =>
      _db.into(_db.boards).insertOnConflictUpdate(_boardCompanion(board));

  @override
  Future<void> deleteBoard(String id) =>
      (_db.delete(_db.boards)..where((t) => t.id.equals(id))).go();

  @override
  Future<void> upsertTile(Tile tile) =>
      _db.into(_db.tiles).insertOnConflictUpdate(_tileCompanion(tile));

  @override
  Future<void> deleteTile(String id) =>
      (_db.delete(_db.tiles)..where((t) => t.id.equals(id))).go();

  @override
  Future<void> replaceTiles(String boardId, List<Tile> tiles) async {
    await _db.transaction(() async {
      await (_db.delete(_db.tiles)..where((t) => t.boardId.equals(boardId))).go();
      for (final tile in tiles) {
        await _db.into(_db.tiles).insert(_tileCompanion(tile));
      }
    });
  }

  // --- Quick controls ------------------------------------------------------
  @override
  Future<List<Tile>> getQuickControls(String profileId) async {
    final rows = await (_db.select(_db.quickControls)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm(expression: t.slot)]))
        .get();
    return rows.map(_toQuickTile).toList();
  }

  @override
  Future<void> replaceQuickControls(String profileId, List<Tile> controls) async {
    await _db.transaction(() async {
      await (_db.delete(_db.quickControls)
            ..where((t) => t.profileId.equals(profileId)))
          .go();
      for (final c in controls) {
        await _db.into(_db.quickControls).insert(_quickCompanion(profileId, c));
      }
    });
  }

  // --- Favorites -----------------------------------------------------------
  @override
  Future<List<Favorite>> getFavorites(String profileId) async {
    final rows = await (_db.select(_db.favorites)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm(expression: t.sortOrder)]))
        .get();
    return rows.map(_toFavorite).toList();
  }

  @override
  Future<void> upsertFavorite(Favorite favorite) =>
      _db.into(_db.favorites).insertOnConflictUpdate(_favoriteCompanion(favorite));

  @override
  Future<void> deleteFavorite(String id) =>
      (_db.delete(_db.favorites)..where((t) => t.id.equals(id))).go();

  // --- Composer draft ------------------------------------------------------
  @override
  Future<List<ComposerItem>> getComposerDraft(String profileId) async {
    final row = await (_db.select(_db.composerDrafts)
          ..where((t) => t.profileId.equals(profileId)))
        .getSingleOrNull();
    if (row == null) return const [];
    return ComposerItem.decodeList(row.itemsJson);
  }

  @override
  Future<void> saveComposerDraft(String profileId, List<ComposerItem> items) =>
      _db.into(_db.composerDrafts).insertOnConflictUpdate(
            ComposerDraftsCompanion.insert(
              profileId: profileId,
              itemsJson: Value(ComposerItem.encodeList(items)),
            ),
          );

  // --- Backup / restore ----------------------------------------------------
  @override
  Future<BackupData> exportData() async {
    final profiles = await getProfiles();
    final boards = <Board>[];
    final quick = <String, List<Tile>>{};
    final favorites = <Favorite>[];
    for (final p in profiles) {
      boards.addAll(await getBoards(p.id));
      quick[p.id] = await getQuickControls(p.id);
      favorites.addAll(await getFavorites(p.id));
    }
    return BackupData(
      profiles: profiles,
      boards: boards,
      quickControls: quick,
      favorites: favorites,
      activeProfileId: await getActiveProfileId(),
    );
  }

  @override
  Future<void> importData(BackupData data) async {
    // The whole replacement runs in one transaction; any thrown error rolls the
    // database back to its prior state (FR-12, acceptance test 6).
    await _db.transaction(() async {
      // Deleting profiles cascades to boards/tiles/quick controls/favorites.
      await _db.delete(_db.profiles).go();
      await _db.delete(_db.composerDrafts).go();

      for (final p in data.profiles) {
        await _db.into(_db.profiles).insert(_profileCompanion(p));
      }
      for (final b in data.boards) {
        await _db.into(_db.boards).insert(_boardCompanion(b));
      }
      for (final b in data.boards) {
        for (final t in b.tiles) {
          await _db.into(_db.tiles).insert(_tileCompanion(t));
        }
      }
      for (final entry in data.quickControls.entries) {
        for (final t in entry.value) {
          await _db.into(_db.quickControls).insert(_quickCompanion(entry.key, t));
        }
      }
      for (final f in data.favorites) {
        await _db.into(_db.favorites).insert(_favoriteCompanion(f));
      }
      final active = data.activeProfileId.isNotEmpty
          ? data.activeProfileId
          : (data.profiles.isNotEmpty ? data.profiles.first.id : '');
      await _setMeta(_activeProfileKey, active);
    });
  }

  // --- Meta helpers --------------------------------------------------------
  Future<String?> _getMeta(String key) async {
    final row = await (_db.select(_db.appMeta)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.appMeta)
      .insertOnConflictUpdate(AppMetaCompanion.insert(key: key, value: value));

  Future<void> _insertProfile(Profile p) =>
      _db.into(_db.profiles).insert(_profileCompanion(p));

  // --- Row <-> domain mapping ---------------------------------------------
  Profile _toProfile(ProfileRow r) => Profile(
        id: r.id,
        name: r.name,
        settings: AppSettings.decode(r.settingsJson),
        caregiverPinHash: r.caregiverPinHash,
      );

  ProfilesCompanion _profileCompanion(Profile p) => ProfilesCompanion.insert(
        id: p.id,
        name: p.name,
        settingsJson: Value(p.settings.encode()),
        caregiverPinHash: Value(p.caregiverPinHash),
      );

  Board _toBoard(BoardRow r, List<Tile> tiles) => Board(
        id: r.id,
        profileId: r.profileId,
        title: r.title,
        rows: r.rows,
        columns: r.columns,
        isCore: r.isCore,
        tiles: tiles,
      );

  BoardsCompanion _boardCompanion(Board b) => BoardsCompanion.insert(
        id: b.id,
        profileId: b.profileId,
        title: b.title,
        rows: Value(b.rows),
        columns: Value(b.columns),
        isCore: Value(b.isCore),
      );

  Tile _toTile(TileRow r) => Tile(
        id: r.id,
        boardId: r.boardId,
        slot: r.slot,
        kind: TileKind.fromDbValue(r.kind),
        label: r.label,
        spokenText: r.spokenText,
        colorRole: ColorRole.fromDbValue(r.colorRole),
        emoji: r.emoji,
        assetRef: r.assetRef,
        targetBoardId: r.targetBoardId,
      );

  TilesCompanion _tileCompanion(Tile t) => TilesCompanion.insert(
        id: t.id,
        boardId: t.boardId,
        slot: t.slot,
        kind: t.kind.asDbValue,
        label: t.label,
        spokenText: t.spokenText,
        colorRole: t.colorRole.asDbValue,
        emoji: Value(t.emoji),
        assetRef: Value(t.assetRef),
        targetBoardId: Value(t.targetBoardId),
      );

  Tile _toQuickTile(QuickControlRow r) => Tile(
        id: r.id,
        boardId: '',
        slot: r.slot,
        kind: TileKind.word,
        label: r.label,
        spokenText: r.spokenText,
        colorRole: ColorRole.fromDbValue(r.colorRole),
        emoji: r.emoji,
        assetRef: r.assetRef,
      );

  QuickControlsCompanion _quickCompanion(String profileId, Tile t) =>
      QuickControlsCompanion.insert(
        id: t.id,
        profileId: profileId,
        slot: t.slot,
        label: t.label,
        spokenText: t.spokenText,
        colorRole: t.colorRole.asDbValue,
        emoji: Value(t.emoji),
        assetRef: Value(t.assetRef),
      );

  Favorite _toFavorite(FavoriteRow r) => Favorite(
        id: r.id,
        profileId: r.profileId,
        items: ComposerItem.decodeList(r.phraseJson),
        sortOrder: r.sortOrder,
        label: r.label,
      );

  FavoritesCompanion _favoriteCompanion(Favorite f) => FavoritesCompanion.insert(
        id: f.id,
        profileId: f.profileId,
        phraseJson: ComposerItem.encodeList(f.items),
        sortOrder: Value(f.sortOrder),
        label: Value(f.label),
      );
}
