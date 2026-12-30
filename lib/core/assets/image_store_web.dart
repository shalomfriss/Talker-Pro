import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

/// Stores photos in the browser without putting image bytes in tile records.
class ImageStore {
  static const _store = 'images';
  static const _uuid = Uuid();
  static final _database = _openDatabase();

  static Future<web.IDBDatabase> _openDatabase() async {
    final request = web.window.indexedDB.open('speakeasy-photos', 1);
    request.onupgradeneeded = (web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_store);
    }.toJS;
    return (await _result(request)) as web.IDBDatabase;
  }

  static Future<JSAny?> _result(web.IDBRequest request) {
    final result = Completer<JSAny?>();
    request.onsuccess = (web.Event _) {
      result.complete(request.result);
    }.toJS;
    request.onerror = (web.Event _) {
      result.completeError(
        StateError(request.error?.message ?? 'Storage failed'),
      );
    }.toJS;
    return result.future;
  }

  Future<String> importImage(XFile file) async {
    return importBytes(
      await file.readAsBytes(),
      extension: p.extension(file.name).toLowerCase(),
    );
  }

  Future<String> importBytes(
    List<int> bytes, {
    String extension = '.jpg',
  }) async {
    final suffix = extension.isEmpty ? '.jpg' : extension;
    final path = '${_uuid.v4()}$suffix';
    final database = await _database;
    final transaction = database.transaction(_store.toJS, 'readwrite');
    final done = Completer<void>();
    transaction.oncomplete = (web.Event _) {
      done.complete();
    }.toJS;
    transaction.onabort = (web.Event _) {
      done.completeError(
        StateError(transaction.error?.message ?? 'Could not save photo'),
      );
    }.toJS;
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    transaction.objectStore(_store).put(data.toJS, path.toJS);
    await done.future;
    return path;
  }

  Future<Uint8List?> read(String path) async {
    final database = await _database;
    final store = database.transaction(_store.toJS).objectStore(_store);
    final value = await _result(store.get(path.toJS));
    return (value as JSUint8Array?)?.toDart;
  }
}
