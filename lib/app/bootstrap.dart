import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/app_repository.dart';
import '../core/speech/speech_service.dart';
import 'app.dart';
import 'providers.dart';

/// Wires concrete dependencies into the provider graph and launches the app.
///
/// Keeping this separate from `main.dart` lets tests and the Drift-backed
/// release build share one launch path while supplying different adapters.
Future<void> bootstrap({
  required AppRepository repository,
  required SpeechService speech,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  await repository.ensureSeeded();
  await speech.init();
  final activeProfileId = await repository.getActiveProfileId();

  runApp(
    ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWithValue(repository),
        speechServiceProvider.overrideWithValue(speech),
        initialProfileIdProvider.overrideWithValue(activeProfileId),
      ],
      child: const SpeakEasyApp(),
    ),
  );
}
