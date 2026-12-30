import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Copies user-imported images into app-private storage. Large images are
/// downsampled at pick time (via image_picker's maxWidth/maxHeight) and we
/// re-encode nothing here beyond copying, keeping metadata handling simple.
///
/// Returns an absolute file path stored as a tile's `assetRef`.
class ImageStore {
  ImageStore({Directory? baseDir}) : _overrideDir = baseDir;

  final Directory? _overrideDir;
  static const _uuid = Uuid();

  Future<Directory> _imagesDir() async {
    final base = _overrideDir ?? await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'images'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<String> importImage(XFile file) => importFromPath(file.path);

  /// Copies [sourcePath] into private storage and returns the new path.
  Future<String> importFromPath(String sourcePath) async {
    final dir = await _imagesDir();
    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = (ext == '.jpg' || ext == '.jpeg' || ext == '.png')
        ? ext
        : '.jpg';
    final dest = p.join(dir.path, '${_uuid.v4()}$safeExt');
    await File(sourcePath).copy(dest);
    return dest;
  }

  /// Writes raw [bytes] into private storage (used when extracting a backup
  /// archive) and returns the new path.
  Future<String> importBytes(
    List<int> bytes, {
    String extension = '.jpg',
  }) async {
    final dir = await _imagesDir();
    final ext = extension.isEmpty ? '.jpg' : extension;
    final dest = p.join(dir.path, '${_uuid.v4()}$ext');
    await File(dest).writeAsBytes(bytes);
    return dest;
  }

  /// Removes a stored image, ignoring missing files.
  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  Future<Uint8List?> read(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }
}
