import '../backup/backup_data.dart';
import '../models/board.dart';
import '../models/composer_item.dart';
import '../models/profile.dart';
import '../models/tile.dart';

/// Persistence boundary for the whole app. The presentation layer depends only
/// on this interface; Phase 2 uses an in-memory implementation and Phase 3
/// swaps in the Drift/SQLite-backed one without touching the UI.
abstract class AppRepository {
  /// Seed the default profile + vocabulary if the store is empty (FR-01).
  Future<void> ensureSeeded();

  // --- Profiles ------------------------------------------------------------
  Future<List<Profile>> getProfiles();
  Future<Profile?> getProfile(String id);
  Future<void> upsertProfile(Profile profile);
  Future<void> deleteProfile(String id);

  Future<String> getActiveProfileId();
  Future<void> setActiveProfileId(String id);

  // --- Boards & tiles ------------------------------------------------------
  /// All boards for a profile, each with its tiles loaded (ordered by slot).
  Future<List<Board>> getBoards(String profileId);
  Future<Board?> getBoard(String boardId);
  Future<void> upsertBoard(Board board);
  Future<void> deleteBoard(String id);

  Future<void> upsertTile(Tile tile);
  Future<void> deleteTile(String id);

  /// Persist a whole board's tile order atomically (editor reorder).
  Future<void> replaceTiles(String boardId, List<Tile> tiles);

  // --- Quick controls (Yes/No/Stop/Help) -----------------------------------
  Future<List<Tile>> getQuickControls(String profileId);
  Future<void> replaceQuickControls(String profileId, List<Tile> controls);

  // --- Favorites -----------------------------------------------------------
  Future<List<Favorite>> getFavorites(String profileId);
  Future<void> upsertFavorite(Favorite favorite);
  Future<void> deleteFavorite(String id);

  // --- Composer draft (persisted per profile) ------------------------------
  Future<List<ComposerItem>> getComposerDraft(String profileId);
  Future<void> saveComposerDraft(String profileId, List<ComposerItem> items);

  // --- Backup / restore ----------------------------------------------------
  /// A full snapshot of persisted data (excludes opt-in history).
  Future<BackupData> exportData();

  /// Replaces the entire store with [data] atomically. Implementations must
  /// roll back on failure so a corrupt import never destroys existing data
  /// (FR-12).
  Future<void> importData(BackupData data);
}
