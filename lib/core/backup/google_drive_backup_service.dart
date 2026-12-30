import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../data/app_repository.dart';
import 'backup_service.dart';

// SETUP REQUIRED:
// iOS  — add your reversed OAuth client ID as a URL scheme in
//         ios/Runner/Info.plist under CFBundleURLTypes, e.g.:
//         <key>CFBundleURLSchemes</key>
//         <array><string>com.googleusercontent.apps.YOUR_CLIENT_ID</string></array>
//         and place your GoogleService-Info.plist in ios/Runner/.
// Android — add google-services.json to android/app/ and apply the
//           com.google.gms.google-services plugin in android/app/build.gradle.
// Docs: https://pub.dev/packages/google_sign_in

const String _kBackupFileName = 'speakeasy-backup.zip';

class GoogleDriveBackupService {
  GoogleDriveBackupService(this._backupService, this._repo);

  final BackupService _backupService;
  final AppRepository _repo;

  static final _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  static bool get isAvailable => !kIsWeb;

  Future<drive.DriveApi> _authenticate() async {
    final account = await _googleSignIn.signIn();
    if (account == null) throw Exception('Google sign-in was cancelled');
    final headers = await account.authHeaders;
    return drive.DriveApi(_AuthenticatedClient(headers));
  }

  Future<void> save() async {
    final data = await _repo.exportData();
    final bytes = await _backupService.exportToBytes(data);
    final api = await _authenticate();

    final existing = await api.files.list(
      q: "name = '$_kBackupFileName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id)',
    );

    final meta = drive.File()..name = _kBackupFileName;
    final media = drive.Media(
      Stream.value(bytes),
      bytes.length,
      contentType: 'application/zip',
    );

    if (existing.files?.isNotEmpty == true) {
      await api.files.update(meta, existing.files!.first.id!,
          uploadMedia: media);
    } else {
      await api.files.create(meta, uploadMedia: media);
    }
  }

  Future<List<int>> load() async {
    final api = await _authenticate();

    final result = await api.files.list(
      q: "name = '$_kBackupFileName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id,name)',
      orderBy: 'modifiedTime desc',
    );

    if (result.files == null || result.files!.isEmpty) {
      throw Exception('No backup found in Google Drive');
    }

    final fileId = result.files!.first.id!;
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }
    return chunks;
  }
}

class _AuthenticatedClient extends http.BaseClient {
  _AuthenticatedClient(this._headers);
  final Map<String, String> _headers;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}
