import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../assets/image_store.dart';
import '../models/tile.dart';
import 'backup_data.dart';

/// Creates and restores backup archives: a ZIP containing `manifest.json`
/// (versioned) plus an `assets/` folder of referenced images. Imports are
/// validated (schema + asset hashes) before any data is replaced, and image
/// extraction happens into app-private storage (FR-12, acceptance test 6).
class BackupService {
  BackupService(this._imageStore);

  final ImageStore _imageStore;

  static const String manifestName = 'manifest.json';
  static const String assetPrefix = 'assets/';

  /// Builds a backup archive from [data] and writes it to [outputPath].
  /// Returns the written file.
  Future<File> exportToFile(BackupData data, String outputPath) async {
    final outFile = File(outputPath);
    await outFile.writeAsBytes(await exportToBytes(data));
    return outFile;
  }

  Future<Uint8List> exportToBytes(BackupData data) async {
    final archive = Archive();
    final assetHashes = <String, String>{};

    for (final srcPath in data.referencedAssetPaths()) {
      final bytes = await _imageStore.read(srcPath);
      if (bytes == null) continue;
      final name = '$assetPrefix${p.basename(srcPath)}';
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
      assetHashes[name] = sha256.convert(bytes).toString();
    }

    final manifest = data.toManifest(assetHashes: assetHashes);
    final manifestBytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(
      ArchiveFile(manifestName, manifestBytes.length, manifestBytes),
    );

    return ZipEncoder().encodeBytes(archive);
  }

  /// Reads and validates a backup archive, extracting images into private
  /// storage and returning a [BackupData] whose asset paths point at the newly
  /// extracted files. Throws [BackupFormatException] on any validation failure
  /// — the caller should only replace data on success.
  Future<BackupData> importFromBytes(List<int> zipBytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw const BackupFormatException('File is not a valid archive');
    }

    final manifestFile = _find(archive, manifestName);
    if (manifestFile == null) {
      throw const BackupFormatException('Archive is missing manifest.json');
    }

    Map<String, dynamic> manifest;
    try {
      manifest =
          jsonDecode(utf8.decode(manifestFile.content as List<int>))
              as Map<String, dynamic>;
    } catch (_) {
      throw const BackupFormatException('manifest.json is not valid JSON');
    }

    BackupData.validateManifest(manifest);
    final assetHashes =
        (manifest['assetHashes'] as Map?)?.cast<String, dynamic>() ?? {};

    // Verify every declared asset is present and unmodified before touching
    // storage. Then extract.
    final newPathByBasename = <String, String>{};
    for (final entry in assetHashes.entries) {
      final archiveFile = _find(archive, entry.key);
      if (archiveFile == null) {
        throw BackupFormatException('Missing asset in archive: ${entry.key}');
      }
      final bytes = archiveFile.content as List<int>;
      final actual = sha256.convert(bytes).toString();
      if (actual != entry.value) {
        throw BackupFormatException(
          'Corrupt asset (hash mismatch): ${entry.key}',
        );
      }
    }

    // All checks passed — now extract images to private storage.
    for (final entry in assetHashes.entries) {
      final archiveFile = _find(archive, entry.key)!;
      final bytes = archiveFile.content as List<int>;
      final tmp = await _imageStore.importBytes(
        bytes,
        extension: p.extension(entry.key),
      );
      newPathByBasename[p.basename(entry.key)] = tmp;
    }

    final data = BackupData.fromManifest(manifest);
    return _rewriteAssetPaths(data, newPathByBasename);
  }

  BackupData _rewriteAssetPaths(
    BackupData data,
    Map<String, String> byBasename,
  ) {
    Tile rewrite(Tile t) {
      final ref = t.assetRef;
      if (ref == null || ref.isEmpty || ref.startsWith('assets/')) return t;
      final replacement = byBasename[p.basename(ref)];
      return replacement == null ? t : t.copyWith(assetRef: replacement);
    }

    final boards = [
      for (final b in data.boards)
        b.copyWith(tiles: [for (final t in b.tiles) rewrite(t)]),
    ];
    final quick = <String, List<Tile>>{
      for (final e in data.quickControls.entries)
        e.key: [for (final t in e.value) rewrite(t)],
    };
    return BackupData(
      profiles: data.profiles,
      boards: boards,
      quickControls: quick,
      favorites: data.favorites,
      activeProfileId: data.activeProfileId,
    );
  }

  ArchiveFile? _find(Archive archive, String name) {
    for (final f in archive.files) {
      if (f.name == name && f.isFile) return f;
    }
    return null;
  }
}

// Boards need copyWith(tiles:) and Tile copyWith(assetRef:), both already exist.
