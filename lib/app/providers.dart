import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/assets/image_store.dart';
import '../core/sfx/sfx_service.dart';
import '../core/backup/backup_service.dart';
import '../core/backup/google_drive_backup_service.dart';
import '../core/backup/icloud_backup_service.dart';
import '../core/data/app_repository.dart';
import '../core/models/app_settings.dart';
import '../core/models/board.dart';
import '../core/models/composer_item.dart';
import '../core/models/enums.dart';
import '../core/models/profile.dart';
import '../core/models/seed_data.dart';
import '../core/models/tile.dart';
import '../core/security/pin.dart';
import '../core/speech/speech_service.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// The persistence layer. Overridden in `bootstrap.dart` with the concrete
/// implementation (in-memory for dev/tests, Drift for release).
final appRepositoryProvider = Provider<AppRepository>(
  (ref) => throw UnimplementedError('appRepositoryProvider must be overridden'),
);

/// The TTS engine. Overridden at boot (fake for tests, flutter_tts for release).
final speechServiceProvider = Provider<SpeechService>(
  (ref) => throw UnimplementedError('speechServiceProvider must be overridden'),
);

/// The active profile id captured at boot. Overridden in `bootstrap.dart`.
final initialProfileIdProvider = Provider<String>(
  (ref) => throw UnimplementedError('initialProfileIdProvider must be overridden'),
);

// --- Active profile id -------------------------------------------------------

class ActiveProfileIdNotifier extends Notifier<String> {
  @override
  String build() => ref.read(initialProfileIdProvider);

  Future<void> switchTo(String id) async {
    await ref.read(appRepositoryProvider).setActiveProfileId(id);
    state = id;
  }
}

final activeProfileIdProvider =
    NotifierProvider<ActiveProfileIdNotifier, String>(ActiveProfileIdNotifier.new);

// --- Current profile + settings ---------------------------------------------

class ProfileNotifier extends AsyncNotifier<Profile> {
  @override
  Future<Profile> build() async {
    final id = ref.watch(activeProfileIdProvider);
    final repo = ref.watch(appRepositoryProvider);
    final profile = await repo.getProfile(id);
    if (profile == null) {
      throw StateError('Active profile "$id" not found');
    }
    // Apply the profile's speech settings to the engine on load / switch.
    await _applySpeechSettings(profile.settings);
    return profile;
  }

  Future<void> _applySpeechSettings(AppSettings s) async {
    final speech = ref.read(speechServiceProvider);
    await speech.configure(
      voiceId: s.voiceId,
      locale: s.locale,
      rate: s.speechRate,
      pitch: s.pitch,
    );
  }

  Future<void> updateSettings(AppSettings settings) async {
    final current = state.value;
    if (current == null) return;
    final updated = current.copyWith(settings: settings);
    await ref.read(appRepositoryProvider).upsertProfile(updated);
    await _applySpeechSettings(settings);
    state = AsyncData(updated);
  }

  Future<void> rename(String name) async {
    final current = state.value;
    if (current == null) return;
    final updated = current.copyWith(name: name);
    await ref.read(appRepositoryProvider).upsertProfile(updated);
    state = AsyncData(updated);
  }

  Future<void> setCaregiverPinHash(String? hash) async {
    final current = state.value;
    if (current == null) return;
    final updated = current.copyWith(caregiverPinHash: hash);
    await ref.read(appRepositoryProvider).upsertProfile(updated);
    state = AsyncData(updated);
  }
}

final profileProvider =
    AsyncNotifierProvider<ProfileNotifier, Profile>(ProfileNotifier.new);

/// Convenience read-only view of the active profile's settings.
final settingsProvider = Provider<AppSettings>((ref) {
  return ref.watch(profileProvider).value?.settings ?? const AppSettings();
});

final allProfilesProvider = FutureProvider<List<Profile>>((ref) {
  // Re-read when the active profile changes (add/delete/rename).
  ref.watch(activeProfileIdProvider);
  ref.watch(profileProvider);
  return ref.watch(appRepositoryProvider).getProfiles();
});

// --- Boards ------------------------------------------------------------------

class BoardsNotifier extends AsyncNotifier<List<Board>> {
  @override
  Future<List<Board>> build() async {
    final id = ref.watch(activeProfileIdProvider);
    return ref.watch(appRepositoryProvider).getBoards(id);
  }

  AppRepository get _repo => ref.read(appRepositoryProvider);

  Future<void> upsertTile(Tile tile) async {
    await _repo.upsertTile(tile);
    ref.invalidateSelf();
    await future;
  }

  Future<void> deleteTile(String id) async {
    await _repo.deleteTile(id);
    ref.invalidateSelf();
    await future;
  }

  Future<void> replaceTiles(String boardId, List<Tile> tiles) async {
    await _repo.replaceTiles(boardId, tiles);
    ref.invalidateSelf();
    await future;
  }

  Future<void> upsertBoard(Board board) async {
    await _repo.upsertBoard(board);
    ref.invalidateSelf();
    await future;
  }

  Future<void> deleteBoard(String id) async {
    await _repo.deleteBoard(id);
    ref.invalidateSelf();
    await future;
  }
}

final boardsProvider =
    AsyncNotifierProvider<BoardsNotifier, List<Board>>(BoardsNotifier.new);

/// A single board by id, derived from [boardsProvider].
final boardProvider = Provider.family<Board?, String>((ref, boardId) {
  final boards = ref.watch(boardsProvider).value ?? const [];
  for (final b in boards) {
    if (b.id == boardId) return b;
  }
  return null;
});

/// The profile's core/home board id.
final coreBoardIdProvider = Provider<String?>((ref) {
  final boards = ref.watch(boardsProvider).value ?? const [];
  for (final b in boards) {
    if (b.isCore) return b.id;
  }
  return boards.isNotEmpty ? boards.first.id : null;
});

final quickControlsProvider = FutureProvider<List<Tile>>((ref) {
  final id = ref.watch(activeProfileIdProvider);
  return ref.watch(appRepositoryProvider).getQuickControls(id);
});

// --- Favorites ---------------------------------------------------------------

class FavoritesNotifier extends AsyncNotifier<List<Favorite>> {
  @override
  Future<List<Favorite>> build() async {
    final id = ref.watch(activeProfileIdProvider);
    return ref.watch(appRepositoryProvider).getFavorites(id);
  }

  Future<void> add(List<ComposerItem> items, {String? label}) async {
    final profileId = ref.read(activeProfileIdProvider);
    final existing = state.value ?? const [];
    final fav = Favorite(
      id: newId(),
      profileId: profileId,
      items: items,
      sortOrder: existing.length,
      label: label,
    );
    await ref.read(appRepositoryProvider).upsertFavorite(fav);
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String id) async {
    await ref.read(appRepositoryProvider).deleteFavorite(id);
    ref.invalidateSelf();
    await future;
  }
}

final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, List<Favorite>>(FavoritesNotifier.new);

// --- Composer ----------------------------------------------------------------

/// Ordered sentence being built. Kept deliberately separate from board
/// navigation so moving between categories never disturbs the draft (FR-07).
class ComposerNotifier extends Notifier<List<ComposerItem>> {
  @override
  List<ComposerItem> build() {
    final id = ref.watch(activeProfileIdProvider);
    // Load any persisted draft for this profile asynchronously.
    _loadDraft(id);
    return const [];
  }

  Future<void> _loadDraft(String profileId) async {
    final items = await ref.read(appRepositoryProvider).getComposerDraft(profileId);
    if (items.isNotEmpty) state = items;
  }

  Future<void> _persist() async {
    final id = ref.read(activeProfileIdProvider);
    await ref.read(appRepositoryProvider).saveComposerDraft(id, state);
  }

  /// Appends a tile's snapshot to the composer (FR-02).
  void addFromTile(Tile tile) {
    state = [
      ...state,
      ComposerItem(
        id: newId(),
        displayText: tile.label,
        spokenText: tile.effectiveSpokenText,
        tileId: tile.id,
        emoji: tile.emoji,
        assetRef: tile.assetRef,
      ),
    ];
    _persist();
  }

  /// Appends free-typed text (FR-09).
  void addText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    state = [
      ...state,
      ComposerItem(id: newId(), displayText: trimmed, spokenText: trimmed),
    ];
    _persist();
  }

  void loadItems(List<ComposerItem> items) {
    // Re-id so chips are individually removable even if the same word repeats.
    state = [
      for (final i in items)
        ComposerItem(
          id: newId(),
          displayText: i.displayText,
          spokenText: i.spokenText,
          tileId: i.tileId,
          emoji: i.emoji,
          assetRef: i.assetRef,
        ),
    ];
    _persist();
  }

  void removeLast() {
    if (state.isEmpty) return;
    state = state.sublist(0, state.length - 1);
    _persist();
  }

  void removeById(String id) {
    state = state.where((e) => e.id != id).toList();
    _persist();
  }

  void clear() {
    if (state.isEmpty) return;
    state = const [];
    _persist();
  }

  String get spokenPhrase => state.map((e) => e.spokenText).join(' ');
}

final composerProvider =
    NotifierProvider<ComposerNotifier, List<ComposerItem>>(ComposerNotifier.new);

// --- Profile management ------------------------------------------------------

class ProfilesController {
  ProfilesController(this._ref);
  final Ref _ref;

  AppRepository get _repo => _ref.read(appRepositoryProvider);

  Future<String> addProfile(String name) async {
    final id = newId();
    final bundle = SeedData.buildForProfile(id, name.trim().isEmpty ? 'New profile' : name.trim());
    await _repo.upsertProfile(bundle.profile);
    for (final board in bundle.boards) {
      await _repo.upsertBoard(board);
      for (final tile in board.tiles) {
        await _repo.upsertTile(tile);
      }
    }
    await _repo.replaceQuickControls(id, bundle.quickControls);
    for (final fav in bundle.favorites) {
      await _repo.upsertFavorite(fav);
    }
    _ref.invalidate(allProfilesProvider);
    return id;
  }

  Future<void> rename(String profileId, String name) async {
    final p = await _repo.getProfile(profileId);
    if (p == null) return;
    await _repo.upsertProfile(p.copyWith(name: name));
    if (profileId == _ref.read(activeProfileIdProvider)) {
      _ref.invalidate(profileProvider);
    }
    _ref.invalidate(allProfilesProvider);
  }

  Future<void> delete(String profileId) async {
    final profiles = await _repo.getProfiles();
    if (profiles.length <= 1) return; // keep at least one profile
    await _repo.deleteProfile(profileId);
    final newActive = await _repo.getActiveProfileId();
    await _ref.read(activeProfileIdProvider.notifier).switchTo(newActive);
    _ref.invalidate(allProfilesProvider);
  }

  /// Sets or clears the caregiver PIN (pass null to clear).
  Future<void> setPin(String profileId, String? pin) async {
    final p = await _repo.getProfile(profileId);
    if (p == null) return;
    final hash = (pin == null || pin.isEmpty) ? null : CaregiverPin.hash(pin);
    await _repo.upsertProfile(p.copyWith(caregiverPinHash: hash));
    if (profileId == _ref.read(activeProfileIdProvider)) {
      _ref.invalidate(profileProvider);
    }
    _ref.invalidate(allProfilesProvider);
  }
}

final profilesControllerProvider =
    Provider<ProfilesController>((ref) => ProfilesController(ref));

// --- Assets & backup ---------------------------------------------------------

final imageStoreProvider = Provider<ImageStore>((ref) => ImageStore());

final sfxServiceProvider = Provider<SfxService>((ref) {
  final service = SfxService();
  ref.onDispose(service.dispose);
  return service;
});

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.read(imageStoreProvider)),
);

/// Controller for whole-store export/import. Invalidates derived providers
/// after a successful import so the UI reflects the restored data.
class BackupController {
  BackupController(this._ref);
  final Ref _ref;

  Future<void> importFromBytes(List<int> bytes) async {
    final service = _ref.read(backupServiceProvider);
    final repo = _ref.read(appRepositoryProvider);
    // Validation happens inside the service; a throw here leaves data intact.
    final data = await service.importFromBytes(bytes);
    await repo.importData(data);
    final newActive = await repo.getActiveProfileId();
    // Refresh everything that depends on persisted data.
    await _ref.read(activeProfileIdProvider.notifier).switchTo(newActive);
    _ref.invalidate(profileProvider);
    _ref.invalidate(boardsProvider);
    _ref.invalidate(favoritesProvider);
    _ref.invalidate(quickControlsProvider);
  }
}

final backupControllerProvider =
    Provider<BackupController>((ref) => BackupController(ref));

// --- iCloud backup -----------------------------------------------------------

final iCloudBackupServiceProvider = Provider<ICloudBackupService>(
  (ref) => ICloudBackupService(
    ref.read(backupServiceProvider),
    ref.read(appRepositoryProvider),
  ),
);

class ICloudBackupController {
  ICloudBackupController(this._ref);
  final Ref _ref;

  Future<void> save() => _ref.read(iCloudBackupServiceProvider).save();

  Future<void> restore() async {
    final bytes = await _ref.read(iCloudBackupServiceProvider).load();
    await _ref.read(backupControllerProvider).importFromBytes(bytes);
  }
}

final iCloudBackupControllerProvider =
    Provider<ICloudBackupController>((ref) => ICloudBackupController(ref));

// --- Google Drive backup -----------------------------------------------------

final googleDriveBackupServiceProvider = Provider<GoogleDriveBackupService>(
  (ref) => GoogleDriveBackupService(
    ref.read(backupServiceProvider),
    ref.read(appRepositoryProvider),
  ),
);

class GoogleDriveBackupController {
  GoogleDriveBackupController(this._ref);
  final Ref _ref;

  Future<void> save() =>
      _ref.read(googleDriveBackupServiceProvider).save();

  Future<void> restore() async {
    final bytes = await _ref.read(googleDriveBackupServiceProvider).load();
    await _ref.read(backupControllerProvider).importFromBytes(bytes);
  }
}

final googleDriveBackupControllerProvider =
    Provider<GoogleDriveBackupController>(
        (ref) => GoogleDriveBackupController(ref));

// --- Theme -------------------------------------------------------------------

/// The active theme mode, derived from settings.
final themeModeProvider = Provider<AppThemeMode>((ref) {
  return ref.watch(settingsProvider).themeMode;
});
