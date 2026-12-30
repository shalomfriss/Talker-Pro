import '../backup/backup_data.dart';
import '../models/board.dart';
import '../models/composer_item.dart';
import '../models/profile.dart';
import '../models/seed_data.dart';
import '../models/tile.dart';
import 'app_repository.dart';

/// Non-persistent [AppRepository] backed by in-memory maps. Used in Phase 2 and
/// in tests. State is lost on restart (persistence arrives in Phase 3 via
/// [DriftAppRepository]).
class InMemoryAppRepository implements AppRepository {
  final Map<String, Profile> _profiles = {};
  final Map<String, Board> _boards = {};
  final Map<String, List<Tile>> _quickControls = {};
  final Map<String, List<Favorite>> _favorites = {};
  final Map<String, List<ComposerItem>> _drafts = {};
  String? _activeProfileId;
  bool _seeded = false;

  @override
  Future<void> ensureSeeded() async {
    if (_seeded || _profiles.isNotEmpty) return;
    final bundle = SeedData.build();
    _profiles[bundle.profile.id] = bundle.profile;
    for (final b in bundle.boards) {
      _boards[b.id] = b;
    }
    _quickControls[bundle.profile.id] = List.of(bundle.quickControls);
    _favorites[bundle.profile.id] = List.of(bundle.favorites);
    _activeProfileId = bundle.profile.id;
    _seeded = true;
  }

  @override
  Future<List<Profile>> getProfiles() async => _profiles.values.toList();

  @override
  Future<Profile?> getProfile(String id) async => _profiles[id];

  @override
  Future<void> upsertProfile(Profile profile) async =>
      _profiles[profile.id] = profile;

  @override
  Future<void> deleteProfile(String id) async {
    _profiles.remove(id);
    _boards.removeWhere((_, b) => b.profileId == id);
    _quickControls.remove(id);
    _favorites.remove(id);
    _drafts.remove(id);
    if (_activeProfileId == id) {
      _activeProfileId = _profiles.keys.isNotEmpty ? _profiles.keys.first : null;
    }
  }

  @override
  Future<String> getActiveProfileId() async {
    _activeProfileId ??= _profiles.keys.isNotEmpty ? _profiles.keys.first : '';
    return _activeProfileId ?? '';
  }

  @override
  Future<void> setActiveProfileId(String id) async => _activeProfileId = id;

  @override
  Future<List<Board>> getBoards(String profileId) async {
    final boards =
        _boards.values.where((b) => b.profileId == profileId).toList();
    // Core board first for stable ordering.
    boards.sort((a, b) {
      if (a.isCore != b.isCore) return a.isCore ? -1 : 1;
      return a.title.compareTo(b.title);
    });
    return boards;
  }

  @override
  Future<Board?> getBoard(String boardId) async => _boards[boardId];

  @override
  Future<void> upsertBoard(Board board) async => _boards[board.id] = board;

  @override
  Future<void> deleteBoard(String id) async => _boards.remove(id);

  @override
  Future<void> upsertTile(Tile tile) async {
    final board = _boards[tile.boardId];
    if (board == null) return;
    final tiles = List<Tile>.of(board.tiles)
      ..removeWhere((t) => t.id == tile.id || t.slot == tile.slot);
    tiles.add(tile);
    tiles.sort((a, b) => a.slot.compareTo(b.slot));
    _boards[board.id] = board.copyWith(tiles: tiles);
  }

  @override
  Future<void> deleteTile(String id) async {
    for (final board in _boards.values.toList()) {
      if (board.tiles.any((t) => t.id == id)) {
        final tiles = List<Tile>.of(board.tiles)..removeWhere((t) => t.id == id);
        _boards[board.id] = board.copyWith(tiles: tiles);
      }
    }
  }

  @override
  Future<void> replaceTiles(String boardId, List<Tile> tiles) async {
    final board = _boards[boardId];
    if (board == null) return;
    final sorted = List<Tile>.of(tiles)
      ..sort((a, b) => a.slot.compareTo(b.slot));
    _boards[boardId] = board.copyWith(tiles: sorted);
  }

  @override
  Future<List<Tile>> getQuickControls(String profileId) async =>
      List.of(_quickControls[profileId] ?? const []);

  @override
  Future<void> replaceQuickControls(
          String profileId, List<Tile> controls) async =>
      _quickControls[profileId] = List.of(controls);

  @override
  Future<List<Favorite>> getFavorites(String profileId) async {
    final favs = List<Favorite>.of(_favorites[profileId] ?? const [])
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return favs;
  }

  @override
  Future<void> upsertFavorite(Favorite favorite) async {
    final list = _favorites.putIfAbsent(favorite.profileId, () => []);
    list.removeWhere((f) => f.id == favorite.id);
    list.add(favorite);
  }

  @override
  Future<void> deleteFavorite(String id) async {
    for (final list in _favorites.values) {
      list.removeWhere((f) => f.id == id);
    }
  }

  @override
  Future<List<ComposerItem>> getComposerDraft(String profileId) async =>
      List.of(_drafts[profileId] ?? const []);

  @override
  Future<void> saveComposerDraft(
          String profileId, List<ComposerItem> items) async =>
      _drafts[profileId] = List.of(items);

  @override
  Future<BackupData> exportData() async {
    return BackupData(
      profiles: _profiles.values.toList(),
      boards: _boards.values.toList(),
      quickControls: {
        for (final e in _quickControls.entries) e.key: List.of(e.value),
      },
      favorites: [for (final list in _favorites.values) ...list],
      activeProfileId: await getActiveProfileId(),
    );
  }

  @override
  Future<void> importData(BackupData data) async {
    _profiles.clear();
    _boards.clear();
    _quickControls.clear();
    _favorites.clear();
    _drafts.clear();
    for (final p in data.profiles) {
      _profiles[p.id] = p;
    }
    for (final b in data.boards) {
      _boards[b.id] = b;
    }
    data.quickControls.forEach((k, v) => _quickControls[k] = List.of(v));
    for (final f in data.favorites) {
      _favorites.putIfAbsent(f.profileId, () => []).add(f);
    }
    _activeProfileId = data.activeProfileId.isNotEmpty
        ? data.activeProfileId
        : (_profiles.keys.isNotEmpty ? _profiles.keys.first : null);
    _seeded = true;
  }
}
