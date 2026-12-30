import '../models/board.dart';
import '../models/composer_item.dart';
import '../models/profile.dart';
import '../models/tile.dart';

/// Current backup manifest schema version. Bump on breaking format changes and
/// handle migration on import.
const int kBackupSchemaVersion = 1;

/// A full, serializable snapshot of the app's persisted data (excludes opt-in
/// history, per spec). Used for export/import and whole-store replacement.
class BackupData {
  const BackupData({
    required this.profiles,
    required this.boards,
    required this.quickControls,
    required this.favorites,
    required this.activeProfileId,
  });

  final List<Profile> profiles;
  final List<Board> boards; // each with its tiles
  final Map<String, List<Tile>> quickControls; // profileId -> controls
  final List<Favorite> favorites;
  final String activeProfileId;

  /// All image asset paths referenced by tiles or quick controls.
  Set<String> referencedAssetPaths() {
    final paths = <String>{};
    for (final b in boards) {
      for (final t in b.tiles) {
        final ref = t.assetRef;
        if (ref != null && ref.isNotEmpty && !ref.startsWith('assets/')) {
          paths.add(ref);
        }
      }
    }
    for (final list in quickControls.values) {
      for (final t in list) {
        final ref = t.assetRef;
        if (ref != null && ref.isNotEmpty && !ref.startsWith('assets/')) {
          paths.add(ref);
        }
      }
    }
    return paths;
  }

  Map<String, dynamic> toManifest({Map<String, String> assetHashes = const {}}) => {
        'schemaVersion': kBackupSchemaVersion,
        'app': 'speakeasy',
        'activeProfileId': activeProfileId,
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'boards': boards.map((b) => b.toJson()).toList(),
        'quickControls': quickControls.map(
          (k, v) => MapEntry(k, v.map((t) => t.toJson()).toList()),
        ),
        'favorites': favorites.map((f) => _favoriteToJson(f)).toList(),
        'assetHashes': assetHashes,
      };

  factory BackupData.fromManifest(Map<String, dynamic> json) {
    final quick = <String, List<Tile>>{};
    final rawQuick = (json['quickControls'] as Map?)?.cast<String, dynamic>() ?? {};
    rawQuick.forEach((k, v) {
      quick[k] = ((v as List?) ?? const [])
          .map((e) => Tile.fromJson(e as Map<String, dynamic>))
          .toList();
    });
    return BackupData(
      profiles: ((json['profiles'] as List?) ?? const [])
          .map((e) => Profile.fromJson(e as Map<String, dynamic>))
          .toList(),
      boards: ((json['boards'] as List?) ?? const [])
          .map((e) => Board.fromJson(e as Map<String, dynamic>))
          .toList(),
      quickControls: quick,
      favorites: ((json['favorites'] as List?) ?? const [])
          .map((e) => _favoriteFromJson(e as Map<String, dynamic>))
          .toList(),
      activeProfileId: json['activeProfileId'] as String? ?? '',
    );
  }

  static Map<String, dynamic> _favoriteToJson(Favorite f) => {
        'id': f.id,
        'profileId': f.profileId,
        'phraseJson': ComposerItem.encodeList(f.items),
        'sortOrder': f.sortOrder,
        'label': f.label,
      };

  static Favorite _favoriteFromJson(Map<String, dynamic> json) => Favorite(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        items: ComposerItem.decodeList(json['phraseJson'] as String? ?? '[]'),
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
        label: json['label'] as String?,
      );

  /// Validates the manifest has the expected shape before it is applied.
  /// Throws [BackupFormatException] on any problem.
  static void validateManifest(Map<String, dynamic> json) {
    final version = json['schemaVersion'];
    if (version is! int) {
      throw const BackupFormatException('Missing or invalid schemaVersion');
    }
    if (version > kBackupSchemaVersion) {
      throw BackupFormatException(
          'Backup is from a newer app version (schema $version)');
    }
    if (json['app'] != 'speakeasy') {
      throw const BackupFormatException('Not a SpeakEasy backup');
    }
    if (json['profiles'] is! List || (json['profiles'] as List).isEmpty) {
      throw const BackupFormatException('Backup contains no profiles');
    }
    if (json['boards'] is! List) {
      throw const BackupFormatException('Backup is missing boards');
    }
  }
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatException: $message';
}
