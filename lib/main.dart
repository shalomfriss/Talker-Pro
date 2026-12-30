import 'package:flutter/widgets.dart';

import 'app/bootstrap.dart';
import 'core/database/database.dart';
import 'core/database/drift_app_repository.dart';
import 'core/speech/flutter_tts_speech_service.dart'
    if (dart.library.js_interop) 'core/speech/browser_speech_service.dart';

/// Production entry point.
///
/// Persistence is the Drift/SQLite-backed repository (app-private storage,
/// fully offline). Speech uses the on-device TTS engine.
Future<void> main() async {
  // Must run before constructing plugins (e.g. FlutterTts registers a method
  // call handler in its constructor, which requires the binding).
  WidgetsFlutterBinding.ensureInitialized();

  final database = AppDatabase();
  await bootstrap(
    repository: DriftAppRepository(database),
    speech: createSpeechService(),
  );
}
